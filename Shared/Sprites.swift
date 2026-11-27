import Foundation

enum Sprites {
    static let duck = Sprite([
        "......KKK....",
        ".....KWWWK...",
        ".....KWKWKK..",
        ".....KWWWOOK.",
        "......KWWKK..",
        "K.....KWWK...",
        "KK...KWWWWK..",
        "KWKKKWWWWWWK.",
        "KWWWWWWLWWWK.",
        ".KWWWLLLWWK..",
        "..KKKKKKKK...",
    ])

    static let duckling = Sprite([
        "..KKK...",
        ".KYYYK..",
        ".KYKYOO.",
        "KKYYYK..",
        "KYYYYYK.",
        "KYyYYYK.",
        ".KKKKK..",
    ])

    static let chicken = Sprite([
        "....RR.....",
        "...KRRK....",
        "..KWWWK....",
        "..KWKWOO...",
        "..KWWWOK...",
        "..RKWWK....",
        "K..KWWWK...",
        "KK.KWWWWK..",
        "KWKWWWWWWK.",
        "KWWWWLLWWK.",
        ".KWWWWWWK..",
        "..KKOKOKK..",
    ])

    static let tree = Sprite([
        "....KKKKK....",
        "..KKGGGHGKK..",
        ".KGGHHGGGGGK.",
        "KGGGHGGGgGGGK",
        "KGHGGGGGGGgGK",
        "KGGGGGgGGGGGK",
        "KgGGGGGGGHGgK",
        ".KgGGgGGGGgK.",
        "..KKgggggKK..",
        "....KKBKK....",
        ".....KBK.....",
        ".....KBbK....",
        ".....KBbK....",
        "....KBBbK....",
        "...KBBBBbK...",
        "...KKKKKKK...",
    ])

    static let sapling = Sprite([
        "..KKK..",
        ".KGHGK.",
        "KGGGgGK",
        ".KgGgK.",
        "..KBK..",
        "..KBK..",
        ".KBBbK.",
        ".KKKKK.",
    ])

    static let well = Sprite([
        "...KKKKKKKK...",
        "..KbBBBBBBbK..",
        ".KbBBBBBBBBbK.",
        "KKKKKKKKKKKKKK",
        "...Kb....bK...",
        "...Kb.KK.bK...",
        "...Kb.KK.bK...",
        ".KKKKKKKKKKKK.",
        "KSSsSSSSsSSSSK",
        "KSUUUUUUUUUUSK",
        "KsSSSSsSSSSsSK",
        "KSSSsSSSSSsSSK",
        "KsSSSSSSsSSSSK",
        ".KKKKKKKKKKKK.",
    ])

    static let egg = Sprite([
        ".KKK.",
        "KEEEK",
        "KEEEK",
        "KEEeK",
        "KEeeK",
        ".KKK.",
    ])

    static let coin = Sprite([
        ".KKK.",
        "KZYyK",
        "KYYyK",
        "KyyyK",
        ".KKK.",
    ])

    static let sparkle = Sprite([
        "..Z..",
        "..Y..",
        "ZYCYZ",
        "..Y..",
        "..Z..",
    ])

    static let sun = Sprite([
        "....Z....",
        ".Z.KKK.Z.",
        "..KYYYK..",
        ".KYYYYYK.",
        "ZKYYYYYKZ",
        ".KYYYyYK.",
        "..KYyyK..",
        ".Z.KKK.Z.",
        "....Z....",
    ])

    static let moon = Sprite([
        "..KKK..",
        ".KEEK..",
        "KEEK...",
        "KEEK...",
        "KEEEK..",
        ".KEEEKK",
        "..KKK..",
    ])

    static let cloud = Sprite([
        ".....KKKK.......",
        "...KKCCCCKKK....",
        "..KCCCCCCCCCKK..",
        ".KCCCCCCCCCCCCK.",
        "KCCCLCCCCCCLCCCK",
        ".KKKKKKKKKKKKKK.",
    ])

    static let barn = Sprite([
        ".......KK.......",
        ".....KKRRKK.....",
        "...KKRRRRRRKK...",
        ".KKRRRRRRRRRRKK.",
        "KRRRRRRWWRRRRRRK",
        "KKKKKKKKKKKKKKKK",
        ".KRRRRRRRRRRRRK.",
        ".KRWWRKKKKRWWRK.",
        ".KRWWRKbbKRWWRK.",
        ".KRRRRKbbKRRRRK.",
        ".KRRRRKbbKRRRRK.",
        ".KRRRRKbbKRRRRK.",
        ".KKKKKKKKKKKKKK.",
    ])
}

extension AnimalKind {
    var sprite: Sprite {
        switch self {
        case .duck: return Sprites.duck
        case .chicken: return Sprites.chicken
        case .tree: return Sprites.tree
        case .well: return Sprites.well
        }
    }
}
