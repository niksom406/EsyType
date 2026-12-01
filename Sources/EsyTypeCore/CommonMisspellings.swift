import Foundation

/// Everyday English misspellings, fixed by Clean (Style ▸ Fix common misspellings). Only spellings that are never a
/// real word, so nothing correct is ever changed ("could of" is left out: "we could of course go").
public enum CommonMisspellings {
    public static let fixes: [String: String] = [
        "alot": "a lot", "aswell": "as well", "atleast": "at least", "eachother": "each other", "everytime": "every time",
        "infact": "in fact", "inspite": "in spite", "noone": "no one", "thankyou": "thank you", "incase": "in case",
        "definately": "definitely", "definatly": "definitely", "seperate": "separate", "seperately": "separately",
        "recieve": "receive", "recieved": "received", "wierd": "weird", "untill": "until", "occured": "occurred",
        "occurence": "occurrence", "goverment": "government", "tommorow": "tomorrow", "tomorow": "tomorrow",
        "accomodate": "accommodate", "accomodation": "accommodation", "begining": "beginning", "beleive": "believe",
        "calender": "calendar", "concious": "conscious", "existance": "existence", "occassion": "occasion",
        "publically": "publicly", "truely": "truly", "wich": "which", "thier": "their", "freind": "friend",
        "neccessary": "necessary", "necesary": "necessary", "reccomend": "recommend", "recomend": "recommend",
        "adress": "address", "arguement": "argument", "enviroment": "environment", "independant": "independent",
        "maintainance": "maintenance", "persue": "pursue", "suprise": "surprise", "tounge": "tongue",
        "acheive": "achieve", "basicly": "basically", "beggining": "beginning", "buisness": "business",
        "collegue": "colleague", "comming": "coming", "commited": "committed", "embarass": "embarrass",
        "finaly": "finally", "foward": "forward", "garantee": "guarantee", "happend": "happened",
        "immediatly": "immediately", "knowlege": "knowledge", "occuring": "occurring",
        "posession": "possession", "prefered": "preferred", "realy": "really", "refered": "referred",
        "succesful": "successful", "sucessful": "successful", "tecnology": "technology", "trully": "truly",
        "usualy": "usually", "wether": "whether", "writting": "writing",
    ]

    /// Fixes whole words only, keeping a capital first letter ("Definately" → "Definitely").
    public static func fix(_ text: String) -> String {
        text.replacing(/[\p{L}]+/) { match -> String in
            let word = String(match.output)
            guard let fixed = fixes[word.lowercased()] else { return word }
            return word.first!.isUppercase ? fixed.prefix(1).uppercased() + fixed.dropFirst() : fixed
        }
    }
}
