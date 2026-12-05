import SwiftUI
import UIKit
import QuickLook
import Supabase

/// LOKI's sealed record of a post's exact text: a SHA-256 fingerprint, when it was posted,
/// and a seal only LOKI's server can make. Only the author can read their receipts.
struct AuthorshipReceipt: Decodable, Sendable {
    let id: UUID
    let postID: UUID
    let version: Int
    let title: String
    let sha256: String
    let postedAt: String
    let issuedAt: String
    let signature: String
    var tsaToken: String?

    enum CodingKeys: String, CodingKey {
        case id, version, title, sha256, signature
        case postID = "post_id", postedAt = "posted_at", issuedAt = "issued_at", tsaToken = "tsa_token"
    }

    /// Where anyone can check a certificate.
    static let verifyPage = "https://plumbermalumber.github.io/loki-privacy/verify/"

    var verifyURL: String { "\(Self.verifyPage)?r=\(id.uuidString.lowercased())&s=\(signature)" }

    static func latest(for post: UUID) async throws -> AuthorshipReceipt {
        try await supabase.from("post_receipts")
            .select()
            .eq("post_id", value: post)
            .order("version", ascending: false)
            .limit(1)
            .single()
            .execute().value
    }

    private struct AttachParams: Encodable, Sendable { let p_receipt: UUID; let p_token: String }

    /// Asks a free, independent timestamp service (FreeTSA.org) to sign the fingerprint.
    /// Only the 32-byte fingerprint is sent, never the text. Returns the token, base64.
    static func independentTimestamp(sha256 hex: String) async -> String? {
        guard let hash = Data(hexString: hex), hash.count == 32,
              let url = URL(string: "https://freetsa.org/tsr") else { return nil }
        // An RFC 3161 TimeStampReq for a SHA-256 hash, asking for the service's certificate.
        var der = Data([0x30, 0x39, 0x02, 0x01, 0x01, 0x30, 0x31, 0x30, 0x0D, 0x06, 0x09,
                        0x60, 0x86, 0x48, 0x01, 0x65, 0x03, 0x04, 0x02, 0x01, 0x05, 0x00, 0x04, 0x20])
        der.append(hash)
        der.append(contentsOf: [0x01, 0x01, 0xFF])
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue("application/timestamp-query", forHTTPHeaderField: "Content-Type")
        request.httpBody = der
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              granted(data) else { return nil }
        return data.base64EncodedString()
    }

    /// True if a TimeStampResp says "granted" (status 0 or 1).
    private static func granted(_ d: Data) -> Bool {
        let b = [UInt8](d.prefix(16))
        guard b.count > 8, b[0] == 0x30 else { return false }
        var i = 1
        if b[i] & 0x80 != 0 { i += 1 + Int(b[i] & 0x7F) } else { i += 1 }
        guard i + 4 < b.count, b[i] == 0x30 else { return false }
        i += 2
        guard b[i] == 0x02, b[i + 1] == 0x01 else { return false }
        return b[i + 2] <= 1
    }

    func attach(token: String) async {
        _ = try? await supabase.rpc("attach_timestamp", params: AttachParams(p_receipt: id, p_token: token)).execute()
    }
}

extension Data {
    init?(hexString: String) {
        var data = Data()
        var chars = hexString.makeIterator()
        while let a = chars.next() {
            guard let b = chars.next(), let byte = UInt8(String([a, b]), radix: 16) else { return nil }
            data.append(byte)
        }
        self = data
    }
}

/// The Certificate of Authorship, as a PDF. Made on the iPhone; only the author has it.
enum CertificatePDF {
    @MainActor
    static func make(post: Post, receipt: AuthorshipReceipt, loki: String) -> URL? {
        let html = page(post: post, receipt: receipt, loki: loki)
        let formatter = UIMarkupTextPrintFormatter(markupText: html)
        let renderer = UIPrintPageRenderer()
        renderer.addPrintFormatter(formatter, startingAtPageAt: 0)
        let paper = CGRect(x: 0, y: 0, width: 612, height: 792)
        renderer.setValue(paper, forKey: "paperRect")
        renderer.setValue(paper.insetBy(dx: 54, dy: 54), forKey: "printableRect")
        let data = NSMutableData()
        UIGraphicsBeginPDFContextToData(data, paper, [kCGPDFContextTitle as String: "LOKI Certificate of Authorship"])
        renderer.prepare(forDrawingPages: NSRange(location: 0, length: renderer.numberOfPages))
        for i in 0..<renderer.numberOfPages {
            UIGraphicsBeginPDFPage()
            renderer.drawPage(at: i, in: UIGraphicsGetPDFContextBounds())
        }
        UIGraphicsEndPDFContext()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("LOKI Certificate of Authorship.pdf")
        do { try data.write(to: url, options: .completeFileProtection) } catch { return nil }
        return url
    }

    private static func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\n", with: "<br>")
    }

    private static func when(_ iso: String) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = f.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
        guard let date else { return iso }
        let out = DateFormatter()
        out.dateFormat = "MMMM d, yyyy 'at' HH:mm:ss 'UTC'"
        out.timeZone = TimeZone(identifier: "UTC")
        out.locale = Locale(identifier: "en_US_POSIX")
        return out.string(from: date)
    }

    private static func page(post: Post, receipt r: AuthorshipReceipt, loki: String) -> String {
        let tsa = r.tsaToken.map { token in
            """
            <h2>Independent timestamp</h2>
            <p>FreeTSA.org, a public timestamp service separate from LOKI, signed this fingerprint (RFC 3161). It proves the text existed at that time even without LOKI. To check it, save the token below as a .tsr file and run: <span class="mono">openssl ts -verify -digest \(r.sha256) -in token.tsr -CAfile cacert.pem -untrusted tsa.crt</span> (certificates from freetsa.org).</p>
            <p class="mono small">\(token)</p>
            """
        } ?? "<p class=\"small\">No independent timestamp was attached (the timestamp service didn't answer). LOKI's seal below still holds.</p>"
        return """
        <html><head><style>
        body { font-family: 'Times New Roman', serif; color: #1a1a1a; font-size: 12pt; }
        h1 { font-size: 24pt; letter-spacing: 6px; text-align: center; margin: 0; }
        .sub { text-align: center; font-size: 13pt; margin-top: 2px; color: #444; }
        h2 { font-size: 13pt; margin: 18px 0 6px; border-bottom: 1px solid #999; padding-bottom: 2px; }
        td { padding: 3px 10px 3px 0; vertical-align: top; } td.k { color: #555; white-space: nowrap; }
        .mono { font-family: Menlo, Courier, monospace; font-size: 9pt; word-break: break-all; }
        .small { font-size: 9pt; color: #444; }
        .text { font-size: 11pt; line-height: 1.4; }
        </style></head><body>
        <h1>LOKI</h1>
        <div class="sub">Certificate of Authorship</div>
        <p>This certifies that the account known on LOKI as <b>\(esc(loki))</b> published the text in the appendix, exactly as shown, at the time below. LOKI recorded it and sealed the record on its server.</p>
        <table>
        <tr><td class="k">Title</td><td><b>\(esc(r.title))</b></td></tr>
        <tr><td class="k">Version</td><td>\(r.version)</td></tr>
        <tr><td class="k">Published</td><td>\(when(r.postedAt))</td></tr>
        <tr><td class="k">Recorded</td><td>\(when(r.issuedAt))</td></tr>
        <tr><td class="k">Fingerprint</td><td class="mono">SHA-256 \(r.sha256)</td></tr>
        <tr><td class="k">Receipt</td><td class="mono">\(r.id.uuidString.lowercased())</td></tr>
        <tr><td class="k">Seal</td><td class="mono">\(r.signature)</td></tr>
        </table>
        <h2>Check this certificate</h2>
        <p>Anyone can check it at <span class="mono">\(esc(r.verifyURL))</span>. The page confirms the seal and shows the fingerprint; you can also paste the appendix text there to confirm it matches.</p>
        \(tsa)
        <p class="small">Whoever holds this certificate can show they wrote this post. LOKI never publishes who is behind a Loki number. A certificate proves who published the text and when, not that the argument is right or original in every idea. Not legal advice.</p>
        <h2 style="page-break-before: always;">Appendix: the exact text</h2>
        <p class="small">The fingerprint is the SHA-256 of these three parts joined with a blank line between each (title, thesis, body), in UTF-8.</p>
        <div class="text"><b>\(esc(post.title))</b><br><br>\(esc(post.thesis))<br><br>\(esc(post.body))</div>
        </body></html>
        """
    }
}

/// In Your post: makes the certificate (adding an independent timestamp the first time) and opens it.
struct CertificateButton: View {
    let post: Post
    @Environment(AppModel.self) private var model
    @State private var url: URL?
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { make() } label: {
                HStack(spacing: 8) {
                    if busy { ProgressView().tint(Color.lokiMuted) }
                    Label("Certificate of Authorship", systemImage: "checkmark.seal")
                        .font(LokiFont.uiBold(15))
                }
                .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.glass)
            .disabled(busy)
            .quickLookPreview($url)
            Text("Proof you wrote this, sealed by LOKI with an independent timestamp. Only you have it; share it when credit matters.")
                .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            ErrorLine(text: error)
        }
    }

    private func make() {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                var receipt = try await AuthorshipReceipt.latest(for: post.id)
                if receipt.tsaToken == nil, let token = await AuthorshipReceipt.independentTimestamp(sha256: receipt.sha256) {
                    await receipt.attach(token: token)
                    receipt.tsaToken = token
                }
                url = CertificatePDF.make(post: post, receipt: receipt, loki: model.profile?.penName ?? "Loki")
                if url == nil { error = "Couldn't make the PDF. Try again." }
            } catch {
                self.error = "LOKI doesn't have a receipt for this post yet. If this keeps happening, the database needs the latest update."
            }
        }
    }
}
