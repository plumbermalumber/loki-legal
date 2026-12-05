import Foundation

/// Reference lists shared with the web prototype: categories, places, courts, kinds of law.
enum Legal {
    /// The main areas of law, each with its topics. Every topic name that posts already use is kept.
    static let groups: [(name: String, categories: [String])] = [
        ("Constitutional", ["1st Amendment: Speech & Press", "1st Amendment: Religion", "2nd Amendment", "4th Amendment", "5th Amendment: Due Process & Self-Incrimination", "Takings", "6th Amendment", "8th Amendment", "14th Amendment: Due Process", "14th Amendment: Equal Protection", "Federalism & 10th Amendment", "Commerce Clause", "Separation of Powers"]),
        ("Criminal", ["Criminal Procedure", "Sentencing", "Evidence", "Policing", "Prisons & Reentry", "Juvenile Justice"]),
        ("Civil Rights", ["Qualified Immunity & § 1983", "Voting Rights", "Disability Rights", "Discrimination"]),
        ("Government", ["Administrative Law", "Preemption", "Statutory Interpretation", "Local Ordinances", "Licensing & Occupational Rules", "Elections & Campaign Finance"]),
        ("Courts & Procedure", ["Civil Procedure", "Access to Courts & Legal Aid", "Judges & Judicial Ethics"]),
        ("Property & Housing", ["Property & Land Use", "Housing & Landlord-Tenant", "Real Estate", "Zoning"]),
        ("Business & Corporate", ["Corporate Governance", "Securities", "Antitrust & Competition", "Consumer Protection", "Bankruptcy", "Small Business"]),
        ("Contracts & Injury", ["Contracts & Arbitration", "Personal Injury & Torts", "Insurance"]),
        ("Employment & Labor", ["Employment", "Labor & Unions", "Wages & Benefits", "Workplace Safety"]),
        ("Family & Estates", ["Family Law", "Child Welfare", "Estates & Probate"]),
        ("Immigration & Citizenship", ["Immigration", "Asylum & Refugees", "Citizenship"]),
        ("Tax & Finance", ["Tax", "Banking & Lending", "Public Spending"]),
        ("Technology & IP", ["Privacy & Technology", "Intellectual Property", "AI & Algorithms", "Internet & Telecom"]),
        ("Health", ["Health Law", "Mental Health", "Drug Policy", "Public Benefits"]),
        ("Environment & Energy", ["Environmental Law", "Energy", "Animals & Wildlife"]),
        ("Education", ["Education Law", "Students' Rights"]),
        ("Other", ["State Constitutional", "International & Human Rights", "Military & Veterans", "Tribal Law", "Other", "Not sure"]),
    ]

    /// Areas from earlier versions of LOKI, and the areas that replaced them.
    static let renamed: [String: [String]] = [
        "Civil & Property": ["Courts & Procedure", "Property & Housing", "Contracts & Injury", "Employment & Labor"],
    ]

    /// Interests with any old area names swapped for the areas that replaced them.
    static func current(_ interests: [String]) -> [String] {
        var out: [String] = []
        for i in interests {
            for n in renamed[i] ?? [i] where !out.contains(n) { out.append(n) }
        }
        return out
    }

    static func group(of category: String) -> String {
        groups.first { $0.categories.contains(category) }?.name ?? "Other"
    }

    /// Topics a member can pick as interests (everything except "Other" and "Not sure").
    static func interestTopics(in group: String) -> [String] {
        (groups.first { $0.name == group }?.categories ?? []).filter { $0 != "Other" && $0 != "Not sure" }
    }

    /// The topic groups someone's interests touch: groups they picked, plus the group of each topic they picked.
    static func interestGroups(_ interests: [String]) -> Set<String> {
        Set(current(interests).compactMap { i in
            groups.contains { $0.name == i } ? i : groups.first { $0.categories.contains(i) }?.name
        })
    }

    /// True when a post's topic is one of someone's interests (a whole group, or that exact topic).
    static func matches(_ interests: [String], category: String) -> Bool {
        let list = current(interests)
        return list.contains(category) || list.contains(group(of: category))
    }

    static let states: [String] = ["Alabama", "Alaska", "Arizona", "Arkansas", "California", "Colorado", "Connecticut", "Delaware", "District of Columbia", "Florida", "Georgia", "Hawaii", "Idaho", "Illinois", "Indiana", "Iowa", "Kansas", "Kentucky", "Louisiana", "Maine", "Maryland", "Massachusetts", "Michigan", "Minnesota", "Mississippi", "Missouri", "Montana", "Nebraska", "Nevada", "New Hampshire", "New Jersey", "New Mexico", "New York", "North Carolina", "North Dakota", "Ohio", "Oklahoma", "Oregon", "Pennsylvania", "Puerto Rico", "Rhode Island", "South Carolina", "South Dakota", "Tennessee", "Texas", "Utah", "Vermont", "Virginia", "Washington", "West Virginia", "Wisconsin", "Wyoming"]

    static let federalCourts: [String] = ["Nationwide", "1st Circuit", "2nd Circuit", "3rd Circuit", "4th Circuit", "5th Circuit", "6th Circuit", "7th Circuit", "8th Circuit", "9th Circuit", "10th Circuit", "11th Circuit", "D.C. Circuit", "Federal Circuit"]

    /// Where the law comes from, with a plain explanation.
    static let levels: [(name: String, explanation: String)] = [
        ("Federal", "Congress, a federal agency, or federal courts"),
        ("State", "A state legislature, state agency, or state courts"),
        ("Local", "A city, county, or local board"),
        ("Tribal", "A tribal government"),
        ("Multiple", "Applies in many places"),
        ("Not sure", "You're not sure where it comes from. That's fine."),
    ]

    struct LawType {
        let name: String
        let tip: String
        let examples: [String: String]   // by level
    }

    static let lawTypes: [LawType] = [
        LawType(name: "Statute", tip: "A law passed by a legislature.", examples: ["Federal": "18 U.S.C. § 2703(d)", "State": "Cal. Penal Code § 1546.1"]),
        LawType(name: "Regulation", tip: "A rule written by an agency under a statute.", examples: ["Federal": "40 C.F.R. § 1500.1", "State": "N.Y. Comp. Codes R. & Regs. tit. 10, § 405.1"]),
        LawType(name: "Ordinance", tip: "A city or county law.", examples: ["Local": "Austin City Code § 9-2-1"]),
        LawType(name: "Constitutional provision", tip: "A clause of a federal or state constitution.", examples: ["Federal": "U.S. Const. amend. IV", "State": "Tex. Const. art. I, § 9"]),
        LawType(name: "Court precedent or doctrine", tip: "A rule created by courts, like qualified immunity or the third-party doctrine.", examples: ["Federal": "Qualified immunity under Harlow v. Fitzgerald, 457 U.S. 800 (1982)"]),
        LawType(name: "Agency policy or practice", tip: "Something an agency does without a formal rule, like a policing practice.", examples: [:]),
        LawType(name: "Court rule", tip: "A rule of procedure or evidence.", examples: ["Federal": "Fed. R. Crim. P. 41"]),
    ]

    static func lawType(_ name: String) -> LawType? { lawTypes.first { $0.name == name } }

    /// Free sites for finding the text of a law, keyed by "Level|Type" ("*" matches any level).
    static let finders: [String: [(name: String, url: String)]] = [
        "Federal|Statute": [("U.S. Code", "https://uscode.house.gov/"), ("Cornell LII", "https://www.law.cornell.edu/uscode/text")],
        "Federal|Regulation": [("eCFR", "https://www.ecfr.gov/")],
        "Federal|Constitutional provision": [("Constitution Annotated", "https://constitution.congress.gov/")],
        "Federal|Court rule": [("Cornell LII rules", "https://www.law.cornell.edu/rules")],
        "State|Statute": [("Justia state codes", "https://law.justia.com/codes/")],
        "State|Regulation": [("Cornell LII state regs", "https://www.law.cornell.edu/regulations")],
        "State|Constitutional provision": [("Justia state codes", "https://law.justia.com/codes/")],
        "Local|Ordinance": [("Municode Library", "https://library.municode.com/"), ("American Legal", "https://codelibrary.amlegal.com/")],
        "*|Court precedent or doctrine": [("CourtListener", "https://www.courtlistener.com/")],
    ]

    static func finders(level: String, type: String) -> [(name: String, url: String)] {
        finders["\(level)|\(type)"] ?? finders["*|\(type)"] ?? []
    }
}
