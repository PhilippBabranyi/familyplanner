import Foundation

/// The headings of a list as the person sees them. What is stored in the list stays German ("Obst & Gemüse"): it is
/// the key by which items are sorted and by which the family's lists match, whatever language a phone shows. Only the
/// display changes, and only for the headings the app and its sorting know; a heading somebody typed stays as typed.
enum ListHeading {
    /// The headings of the supermarket groups, of the sorting, and of a packing list, in English.
    static let english: [String: String] = [
        "Obst & Gemüse": "Fruit & Vegetables",
        "Brot & Backwaren": "Bread & Bakery",
        "Milch & Kühlregal": "Dairy & Chilled",
        "Fleisch & Fisch": "Meat & Fish",
        "Tiefkühl": "Frozen",
        "Konserven & Vorrat": "Tins & Pantry",
        "Backen": "Baking",
        "Gewürze & Öle": "Spices & Oils",
        "Getränke": "Drinks",
        "Haushalt": "Household",
        "Sonstiges": "Other",
        "Kleidung": "Clothing",
        "Hygiene": "Toiletries",
        "Technik": "Electronics",
        "Dokumente": "Documents",
        CustomListContent.generalTitle: "General"
    ]

    /// The stored heading as shown in `language` (the language of the app by default).
    static func display(_ stored: String, language: AppLanguage = LanguageManager.shared.language) -> String {
        language == .en ? english[stored] ?? stored : stored
    }
}
