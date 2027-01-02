import Foundation

/// English words for sorting an item into the group of the supermarket. German words are found anywhere in the name
/// ("Zitronensaft" is fruit); English words only as whole words, so that "minute steak" is not a nut ("nut" in
/// "minute"). A plural ("tomatoes", "berries") counts as the word.
enum ShoppingWords {
    /// The words of one group, in both languages.
    struct Pair {
        let german: [String]
        let english: [String]
    }

    static let produce = [
        "apple", "banana", "pear", "tomato", "cucumber", "lettuce", "salad", "potato", "onion", "garlic",
        "bell pepper", "red pepper", "green pepper", "yellow pepper", "carrot", "lemon", "lime", "orange", "cabbage",
        "mushroom", "broccoli", "spinach", "strawberry", "blueberry", "raspberry", "blackberry", "cranberry",
        "cherry", "grape", "peach", "plum", "mango", "pineapple", "melon", "watermelon", "kiwi", "fruit", "vegetable",
        "veg", "veggie", "parsley", "basil", "cilantro", "mint", "ginger", "leek", "zucchini", "courgette",
        "aubergine", "eggplant", "avocado", "tangerine", "clementine", "pumpkin", "squash", "celery", "radish",
        "sweetcorn", "corn on the cob", "herb", "spring onion", "scallion", "cauliflower", "asparagus", "beetroot",
        "pea", "rocket", "arugula", "kale", "fennel"
    ]
    static let baking = [
        "flour", "sugar", "baking powder", "baking soda", "bicarbonate", "yeast", "vanilla", "cocoa", "chocolate",
        "almond", "nut", "walnut", "hazelnut", "peanut", "pecan", "cashew", "pistachio", "cornstarch", "cornflour",
        "corn starch", "raisin", "baking paper", "parchment paper", "baking parchment", "cinnamon", "gelatin",
        "gelatine", "marzipan", "icing sugar"
    ]
    static let household = [
        "soap", "dish soap", "washing up liquid", "detergent", "toilet paper", "toilet roll", "kitchen roll",
        "paper towel", "bin bag", "trash bag", "garbage bag", "rubbish bag", "bin liner", "sponge", "toothpaste",
        "shampoo", "conditioner", "shower gel", "body wash", "nappy", "diaper", "tissue", "battery", "light bulb",
        "lightbulb", "candle", "tin foil", "aluminium foil", "aluminum foil", "foil", "cling film", "clingfilm",
        "plastic wrap", "cleaner", "bleach", "fabric softener", "dishwasher tablet", "dishwasher tab", "wipe"
    ]

    /// True if the name has one of the words as whole words.
    static func contains(_ name: String, anyOf words: [String]) -> Bool {
        let letters = name.lowercased().split(whereSeparator: { !$0.isLetter })
        let padded = " " + letters.joined(separator: " ") + " "
        return words.contains { word in forms(of: word).contains { padded.contains(" \($0) ") } }
    }

    private static func forms(of word: String) -> [String] {
        var forms = [word, word + "s", word + "es"]
        if word.hasSuffix("y") { forms.append(String(word.dropLast()) + "ies") }
        if word.hasSuffix("f") { forms.append(String(word.dropLast()) + "ves") }
        return forms
    }
}
