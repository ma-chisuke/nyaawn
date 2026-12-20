// The rule "Keep each directory's cat": a change to `allCoats` or to the order of the picks in `lookFor`
// gives every user different cats. These tests fail when that happens, so that it is never an accident.
import Testing
@testable import nyaawn

func describe(_ look: Look) -> String {
    let odd = look.odd.map { String($0, radix: 16) } ?? "-"
    return "\(look.coat.name) eyes=\(look.eyes) odd=\(odd) ears=\(look.ears) long=\(look.longFur) maro=\(look.maro) bob=\(look.bob) acc=\(look.acc)"
}

@Test(arguments: [
    ("/tmp/x", "Blue and white eyes=sleepy odd=- ears=up long=false maro=false bob=false acc=collar(15630246)"),
    ("/Users/me/src/app", "Blue point eyes=sharp odd=- ears=up long=false maro=false bob=false acc=bell(15630246)"),
    ("/Users/me/src/api", "Blue point eyes=sharp odd=- ears=up long=false maro=false bob=false acc=glasses"),
    ("/home/dev/project", "Ragdoll eyes=round odd=- ears=up long=false maro=false bob=false acc=none"),
    ("/work/site", "Blue and white eyes=round odd=- ears=up long=true maro=false bob=false acc=none"),
    ("/work/tools", "Cream eyes=round odd=- ears=up long=false maro=false bob=true acc=collar(4091844)"),
    ("", "Calico eyes=round odd=- ears=up long=true maro=false bob=false acc=glasses"),
    ("a", "Silver tabby eyes=round odd=- ears=fold long=false maro=false bob=true acc=bandana(15245882)"),
    ("/srv/猫", "Abyssinian eyes=sharp odd=- ears=fold long=false maro=false bob=false acc=bell(15245882)"),
    ("/Users/me/notes", "Brown tabby and white eyes=round odd=- ears=up long=true maro=false bob=false acc=none"),
    ("/opt/demo/one", "Brown tabby eyes=dot odd=- ears=up long=false maro=false bob=false acc=none"),
    ("/opt/demo/two", "Brown tabby and white eyes=round odd=- ears=up long=false maro=false bob=true acc=bandana(4091844)"),
])
func aDirectoryKeepsItsCat(directory: String, cat: String) {
    #expect(describe(lookFor(key: directory)) == cat)
}

@Test func theCoatsKeepTheirOrder() {
    // New coats go at the end only with a note in the release notes: the pick is a remainder by the count.
    #expect(allCoats.map(\.name) == [
        "Orange tabby", "Brown tabby", "Calico", "Black", "Tuxedo", "Gray tabby", "White", "Orange and white",
        "Siamese", "Tortoiseshell", "Blue", "Mitted", "Brown tabby and white", "Gray tabby and white", "Piebald",
        "Cream", "Silver tabby", "Dilute calico", "Abyssinian", "Ragdoll", "Blue and white",
        "Tortoiseshell and white", "Chocolate", "Blue point",
    ])
}
