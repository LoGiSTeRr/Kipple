import Foundation
import Vision

/// Says in a word what a picture shows, with the classifier built into macOS. The picture never leaves the Mac.
enum PictureReader {
    /// "Beach", "Dog", "Birthday cake", or nil when the picture shows nothing Kipple is sure of.
    static func subject(of image: CGImage) -> String? {
        let request = VNClassifyImageRequest()
        guard (try? VNImageRequestHandler(cgImage: image, options: [:]).perform([request])) != nil else { return nil }
        // Vision knows per label how sure it has to be to be right nine times out of ten.
        let sure = (request.results ?? []).filter { $0.confidence >= 0.3 && $0.hasMinimumRecall(0.01, forPrecision: 0.9) }
        return subject(labels: Set(sure.map(\.identifier)))
    }

    /// The most telling label wins: a picture of skiers is also "snow", "mountain" and "people".
    static func subject(labels: Set<String>) -> String? {
        names.first { labels.contains($0.label) }?.name
    }

    /// The labels worth a name, most telling first, each with its name when that isn't the label itself. Left out:
    /// labels every other picture gets ("outdoor", "structure"), people's age and body, words that are an animal in one
    /// picture and a dish in the next ("chicken"), and things that are only ever in the background.
    static let names: [(label: String, name: String)] = """
        birthday_cake wedding wedding_dress=Wedding bride=Wedding graduation fireworks jack_o_lantern=Halloween_pumpkin
        christmas_tree christmas_decoration=Christmas santa_claus=Santa_Claus carnival parade concert orchestra rodeo circus
        campfire picnic balloon_hotair=Hot_air_balloon rollercoaster=Roller_coaster ferris_wheel amusement_park

        skiing snowboarding surfing kitesurfing windsurfing wakeboarding waterskiing=Water_skiing scuba=Scuba_diving
        snorkeling rafting kayak=Kayaking canoe=Canoeing golf tennis soccer basketball baseball football rugby cricket_sport=Cricket
        volleyball hockey badminton table_tennis bowling boxing wrestling martial_arts gymnastics yoga ballet
        ice_skating skateboarding rollerskating=Roller_skating cycling motocross karting equestrian=Horse_riding rock_climbing
        skydiving hangglider=Hang_gliding archery billiards chess fishing hiking swimming

        pizza hamburger=Burger sushi ramen pasta spaghetti=Pasta taco=Tacos burrito steak sandwich salad soup seafood pancake=Pancakes
        waffle=Waffles donut=Donuts cupcake=Cupcakes ice_cream cake cookie=Cookies cocktail wine beer coffee

        cat adult_cat=Cat kitten puppy dog horse elephant giraffe zebra lion tiger leopard cheetah panda koala kangaroo gorilla
        chimpanzee orangutan monkey bear polar_bear bison moose elk deer fox wolf rabbit squirrel raccoon hedgehog hamster camel
        llama alpaca hippopotamus=Hippo rhinoceros=Rhino cow sheep goat pig penguin flamingo peacock swan owl eagle parrot
        hummingbird pelican ostrich seagull goose duck bird whale dolphin shark seal sea_lion jellyfish starfish octopus turtle
        tortoise snake lizard alligator_crocodile=Crocodile frog coral_reef aquarium butterfly dragonfly ladybug bee spider fish

        aurora=Northern_lights lightning rainbow volcano waterfall glacier iceberg canyon cave desert lighthouse castle windmill
        vineyard beach sunset_sunrise=Sunset island harbour=Harbor marina cityscape=City skyscraper=City mountain=Mountains cliff
        lake river ocean=Sea forest jungle snow blizzard=Snow moon stadium museum playground swimming_pool=Pool airport
        train_station bridge garden farm

        bouquet=Flowers rose=Roses tulip=Tulips sunflower=Sunflowers orchid cactus flower=Flowers

        airplane helicopter sailboat cruise_ship motorcycle bicycle truck bus train boat automobile=Car car=Car

        guitar piano violin drum=Drums sculpture statue painting graffiti fireplace jewelry map chart diagram whiteboard=Whiteboard
        blackboard=Blackboard handwriting=Handwritten_note

        fruit vegetable=Vegetables bread cheese dessert food
        kitchen living_room bedroom bathroom classroom office street road houseplant tree=Trees
        """.split(whereSeparator: \.isWhitespace).map { entry in
            let parts = entry.split(separator: "=").map(String.init)
            let name = (parts.count > 1 ? parts[1] : parts[0]).replacingOccurrences(of: "_", with: " ")
            return (parts[0], name.prefix(1).uppercased() + name.dropFirst())
        }
}
