import Foundation
import Vision

/// Says in a word what a picture shows, with the classifier built into macOS. The picture never leaves the Mac.
enum PictureReader {
    /// "Beach", "Dog", "Birthday cake", or nil when the picture shows nothing Kipple is sure of.
    static func subject(of image: CGImage) -> String? {
        let request = VNClassifyImageRequest()
        guard (try? VNImageRequestHandler(cgImage: image, options: [:]).perform([request])) != nil else { return nil }
        // Vision knows per label how sure it has to be to be right nine times out of ten. Half sure is the least:
        // below that, a dry ski slope was golf.
        let sure = (request.results ?? []).filter { $0.confidence >= 0.5 && $0.hasMinimumRecall(0.01, forPrecision: 0.9) }
        return subject(labels: Set(sure.map(\.identifier)))
    }

    /// The most telling label wins: a picture of skiers is also "snow", "mountain" and "people".
    static func subject(labels: Set<String>) -> String? {
        names.first { labels.contains($0.label) }?.name
    }

    /// The labels worth a name, most telling first, each with its name when that isn't the label itself. Left out:
    /// labels every other picture gets ("outdoor", "structure"), people's age and body, words that are an animal in one
    /// picture and a dish in the next ("chicken"), parts of a dish ("bread", "vegetable": the picture is of food), and
    /// things that are only ever in the background.
    static let names: [(label: String, name: String)] = """
        birthday_cake wedding wedding_dress=Wedding wedding_cake=Wedding bride=Wedding graduation fireworks jack_o_lantern=Halloween_pumpkin
        christmas_tree christmas_decoration=Christmas santa_claus=Santa_Claus carnival parade concert orchestra rodeo circus
        balloon_hotair=Hot_air_balloon rollercoaster=Roller_coaster ferris_wheel amusement_park snowman sandcastle

        skiing snowboarding sledding surfing kiteboarding=Kitesurfing windsurfing wakeboarding jetski=Jet_skiing scuba=Scuba_diving
        snorkeling rafting kayak=Kayaking canoe=Canoeing golf tennis soccer basketball baseball football rugby cricket_sport=Cricket
        volleyball hockey badminton ping_pong=Table_tennis bowling boxing wrestling martial_arts gymnastics yoga ballet
        ice_skating skateboarding rollerskating=Roller_skating cycling motocross go_kart=Go-karting equestrian=Horse_riding
        rock_climbing skydiving parasailing hangglider=Hang_gliding archery billiards chess fishing hiking swimming

        pizza hamburger=Burger hotdog=Hot_dog sushi ramen pasta spaghetti=Pasta taco=Tacos burrito steak sandwich salad soup seafood
        pancake=Pancakes waffle=Waffles donut=Donuts cupcake=Cupcakes ice_cream cake cookie=Cookies cocktail wine beer coffee
        tea_drink=Tea

        cat adult_cat=Cat kitten dog horse donkey elephant giraffe zebra lion tiger leopard cheetah lynx panda koala kangaroo lemur
        bear bison moose elk deer fox coyote_wolf=Wolf rabbit squirrel raccoon hedgehog hamster otter camel llama
        hippopotamus=Hippo rhinoceros=Rhino cow sheep goat pig penguin flamingo peacock swan stork heron owl eagle parrot toucan
        puffin hummingbird pelican ostrich gull=Seagull bird whale dolphin shark seal sealion=Sea_lion jellyfish starfish turtle
        tortoise snake lizard alligator_crocodile=Crocodile frog coral_reef aquarium butterfly dragonfly ladybug bee spider fish

        aurora=Northern_lights lightning rainbow volcano geyser waterfall glacier iceberg canyon cave sand_dune=Dunes desert lighthouse
        castle ruins pyramid windmill vineyard beach sunset_sunrise=Sunset island harbour=Harbor cityscape=City skyscraper=City
        mountain=Mountains cliff lake river ocean=Sea forest jungle snow blizzard=Snow moon night_sky stadium museum library
        playground pool airport train_station bridge fountain garden farm

        bouquet=Flowers rose=Roses tulip=Tulips sunflower=Sunflowers orchid cactus flower=Flowers

        airplane helicopter sailboat yacht cruise_ship motorcycle bicycle firetruck=Fire_truck truck tractor bus streetcar=Tram train
        boat automobile=Car car=Car

        guitar piano violin drum=Drums saxophone trumpet statue painting graffiti fireplace jewelry map chart diagram whiteboard
        chalkboard=Blackboard handwriting=Handwritten_note receipt bookshelf=Books book=Books

        fruit dessert food
        kitchen living_room bedroom bathroom classroom street road tree=Trees
        """.split(whereSeparator: \.isWhitespace).map { entry in
            let parts = entry.split(separator: "=").map(String.init)
            let name = (parts.count > 1 ? parts[1] : parts[0]).replacingOccurrences(of: "_", with: " ")
            return (parts[0], name.prefix(1).uppercased() + name.dropFirst())
        }
}
