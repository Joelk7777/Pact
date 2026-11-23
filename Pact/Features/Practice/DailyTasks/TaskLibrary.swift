import Foundation

/// A quick, real-world redirect. Ids must match `pact_private.daily_task_library()` on the server.
struct DailyTask: Identifiable, Hashable {
    enum Category: String, CaseIterable, Identifiable {
        case movement, productive, reset, creative
        var id: Self { self }
        var title: String {
            switch self {
            case .movement: "Movement"
            case .productive: "Productive"
            case .reset: "Quick reset"
            case .creative: "Creative"
            }
        }
        var icon: String {
            switch self {
            case .movement: "figure.walk"
            case .productive: "checkmark.circle"
            case .reset: "arrow.counterclockwise"
            case .creative: "pencil.tip"
            }
        }
    }
    let id: String
    let title: String
    let icon: String
    let seconds: Int
    let category: Category
    let instructions: String
    let gentler: String?
    var duration: String { seconds < 60 ? "\(seconds) sec" : "\(seconds / 60) min" }
}

enum TaskLibrary {
    private static func t(_ key: String, _ title: String, _ icon: String, _ seconds: Int, _ category: DailyTask.Category,
                          _ instructions: String, gentler: String? = nil) -> DailyTask {
        DailyTask(id: "task." + key, title: title, icon: icon, seconds: seconds, category: category, instructions: instructions, gentler: gentler)
    }

    static let all: [DailyTask] = [
        t("pushups", "10 push-ups", "figure.strengthtraining.functional", 30, .movement,
          "Hands under your shoulders, lower your chest toward the floor and press back up.",
          gentler: "Drop to your knees, or do them against a wall."),
        t("wallpushups", "Wall push-ups", "figure.strengthtraining.traditional", 25, .movement,
          "Stand an arm’s length from a wall, hands at shoulder height. Bend your elbows toward the wall and press away. Do 10.",
          gentler: "Stand closer to the wall and do 5."),
        t("jumpingjacks", "20 jumping jacks", "figure.mixed.cardio", 25, .movement,
          "Jump your feet apart as your arms rise overhead, then jump back together.",
          gentler: "Step one foot out at a time instead of jumping."),
        t("squats", "15 squats", "figure.strengthtraining.functional", 30, .movement,
          "Feet hip-width apart. Sit back as if into a chair, then stand tall.",
          gentler: "Sit down onto a chair and stand back up 5 times."),
        t("highknees", "High knees", "figure.run", 20, .movement,
          "Jog on the spot, lifting your knees toward hip height for 20 seconds.",
          gentler: "March slowly and lift your knees as high as feels comfortable."),
        t("jog", "Jog in place", "figure.run", 30, .movement,
          "Light, quick steps on the spot for 30 seconds.",
          gentler: "Walk in place instead."),
        t("march", "March in place", "figure.walk", 30, .movement,
          "Lift each knee in turn and swing your arms for 30 seconds.",
          gentler: "Do it seated, lifting one foot at a time."),
        t("calfraises", "15 calf raises", "figure.stand", 20, .movement,
          "Rise onto the balls of your feet, pause, then lower slowly. Hold a wall or chair for balance.",
          gentler: "Do 8, holding on with both hands."),
        t("lunges", "Standing lunges", "figure.step.training", 30, .movement,
          "Step one foot forward, bend both knees gently, then push back. Do 5 on each leg.",
          gentler: "Take a smaller step and bend your knees only a little."),
        t("shadowbox", "Shadowbox", "figure.boxing", 20, .movement,
          "Loose fists, elbows soft. Throw gentle punches into the air for 20 seconds.",
          gentler: "Do it seated with slow punches."),
        t("walk", "Walk a lap", "figure.walk", 30, .movement,
          "Walk around your room, a hallway or outside for 30 seconds.",
          gentler: "Stand and shift your weight from foot to foot."),
        t("reach", "Reach for the ceiling", "figure.flexibility", 15, .movement,
          "Stand tall and stretch both arms overhead. Reach for 15 seconds and breathe normally.",
          gentler: "Reach one arm at a time, seated."),
        t("fold", "Forward fold", "figure.flexibility", 20, .movement,
          "Bend at your hips toward your toes with soft knees. Let your head hang, then roll up slowly.",
          gentler: "Rest your hands on your thighs and lean forward only a little."),
        t("armcircles", "Arm circles", "figure.arms.open", 20, .movement,
          "Arms out to the sides. Make small circles forward for 10 seconds, then backward.",
          gentler: "Keep your arms lower and the circles small."),
        t("shoulderrolls", "Shoulder rolls", "figure.cooldown", 15, .movement,
          "Slowly roll your shoulders up, back and down ten times."),
        t("plank", "Hold a plank", "figure.core.training", 20, .movement,
          "Forearms and toes on the floor, body in one straight line. Hold for 20 seconds.",
          gentler: "Put your knees down, or lean on a counter."),
        t("sidestretch", "Side stretch", "figure.cooldown", 20, .movement,
          "Reach one arm overhead and lean gently to the opposite side. Switch after 10 seconds."),
        t("stairs", "One flight of stairs", "figure.stairs", 30, .movement,
          "Walk up and back down one flight at an easy pace, holding the rail.",
          gentler: "Step up and down on the bottom step 5 times."),

        t("waterplant", "Water a plant", "leaf", 30, .productive,
          "Give one plant a drink. Check the soil first, and add water only if it’s dry."),
        t("makebed", "Make your bed", "bed.double", 30, .productive,
          "Pull the covers straight and set the pillows in place."),
        t("putaway", "Put five things away", "tray.full", 30, .productive,
          "Pick up five things that are out of place and return them to where they belong."),
        t("wipedesk", "Wipe your desk", "sparkles", 30, .productive,
          "Clear the surface and give it a quick wipe."),
        t("foldclothes", "Fold three clothes", "tshirt", 30, .productive,
          "Fold three items of clothing and put them away."),
        t("shoes", "Line up your shoes", "shoeprints.fill", 20, .productive,
          "Pair up the shoes by your door and line them up neatly."),
        t("nightstand", "Tidy your nightstand", "lamp.table", 30, .productive,
          "Clear anything that doesn’t belong and straighten what does."),
        t("refill", "Refill your water bottle", "waterbottle", 20, .productive,
          "Rinse your bottle or glass and refill it with fresh water."),
        t("dish", "Wash one dish", "fork.knife", 30, .productive,
          "Wash, rinse and rack one dish, mug or glass."),
        t("bin", "Empty a small bin", "trash", 30, .productive,
          "Empty one small wastebasket into the main bin."),
        t("shelf", "Straighten a shelf", "books.vertical", 30, .productive,
          "Line up the books or objects on one shelf."),
        t("laundry", "Gather loose laundry", "basket", 30, .productive,
          "Collect clothes from the floor or chair and put them in the basket."),
        t("sink", "Wipe the sink", "bubbles.and.sparkles", 25, .productive,
          "Rinse the basin and wipe the counter around it."),
        t("pockets", "Empty your pockets", "bag", 25, .productive,
          "Empty your pockets or bag and toss anything you don’t need."),

        t("drink", "Drink a glass of water", "drop.fill", 20, .reset,
          "Pour a glass of water and drink it slowly."),
        t("washhands", "Wash your hands", "hands.sparkles", 30, .reset,
          "Wash your hands with soap for 20 seconds and notice the water temperature."),
        t("splash", "Splash your face", "drop", 15, .reset,
          "Splash cool water on your face, then pat it dry.",
          gentler: "Hold a cool, damp cloth to your face instead."),
        t("outside", "Step outside", "door.left.hand.open", 30, .reset,
          "Step outside or onto a balcony for 30 seconds and look at the sky.",
          gentler: "Stand by an open door or window."),
        t("changeroom", "Change rooms", "door.right.hand.open", 15, .reset,
          "Get up and move to a different room for a few minutes."),
        t("phoneaway", "Put your phone across the room", "iphone.slash", 20, .reset,
          "Set your phone face down across the room, wait 20 seconds, then come back."),
        t("curtains", "Open the curtains", "sun.max", 15, .reset,
          "Open the curtains or blinds and let the daylight in."),
        t("window", "Open a window", "wind", 15, .reset,
          "Open a window for a moment of fresh air."),
        t("lights", "Turn on a brighter light", "lightbulb", 10, .reset,
          "Switch on a brighter light or move into a well-lit room."),
        t("neck", "Gentle neck stretch", "figure.mind.and.body", 20, .reset,
          "Slowly tip your ear toward one shoulder, hold for 10 seconds, then switch sides. Don’t force it."),
        t("cold", "Hold something cold", "snowflake", 20, .reset,
          "Hold an ice cube, a cold can or a chilled spoon for 20 seconds.",
          gentler: "Run cool water over your wrists."),
        t("newseat", "Sit somewhere new", "chair", 15, .reset,
          "Move to a different seat or spot in the room."),
        t("lookfar", "Look into the distance", "eye", 20, .reset,
          "Look out a window at the farthest point you can see for 20 seconds."),

        t("sketch", "Sketch something nearby", "pencil.and.scribble", 30, .creative,
          "Draw a quick outline of one object near you. It doesn’t need to be good."),
        t("goal", "Write one goal", "square.and.pencil", 25, .creative,
          "Write one small thing you want to do this week."),
        t("doodle", "Doodle for 20 seconds", "scribble", 20, .creative,
          "Fill a corner of paper with shapes, lines or patterns."),
        t("stack", "Stack five objects", "square.stack.3d.up", 25, .creative,
          "Build a small tower from five safe, unbreakable objects."),
        t("plane", "Fold a paper airplane", "paperplane", 30, .creative,
          "Fold a sheet of paper into a plane and give it one throw."),
        t("toss", "Toss and catch", "hand.raised", 20, .creative,
          "Toss a rolled-up pair of socks from hand to hand 20 times."),
        t("otherhand", "Write with your other hand", "signature", 20, .creative,
          "Write your name three times using your non-dominant hand."),
        t("goodthings", "List three good things", "list.bullet", 30, .creative,
          "Write or say three things that went okay today."),
        t("hum", "Hum a song", "music.note", 20, .creative,
          "Hum the chorus of a song you like."),
        t("pathead", "Pat and rub", "hands.clap", 20, .creative,
          "Pat your head with one hand while rubbing circles on your stomach with the other. Then switch."),
        t("star", "One-line star", "star", 20, .creative,
          "Draw a star without lifting your pen, then try it with your eyes closed."),
        t("letters", "Write today’s date in big letters", "textformat.size", 15, .creative,
          "Write the date as large and neatly as you can on a piece of paper."),
    ]

    static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    static func task(_ id: String) -> DailyTask? { byID[id] }

    /// Device-only plan for the account-free preview. Signed-in plans come from `daily_tasks` on the server.
    static func previewPlan(day: String, avoid: Set<String>) -> [String] {
        let yesterday = PracticeDay.key(PracticeDay.calendar.date(byAdding: .day, value: -1, to: PracticeDay.date(day))!)
        let previous = Set(pick(day: yesterday, excluded: avoid))
        let plan = pick(day: day, excluded: avoid.union(previous))
        return plan.count == 3 ? plan : pick(day: day, excluded: [])
    }

    static func pick(day: String, excluded: Set<String>) -> [String] {
        let ranked = all.filter { !excluded.contains($0.id) }.sorted { rank(day, $0.id) < rank(day, $1.id) }
        var winners = [DailyTask]()
        for task in ranked where !winners.contains(where: { $0.category == task.category }) { winners.append(task) }
        return Array(winners.prefix(3).map(\.id))
    }

    private static func rank(_ day: String, _ id: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in "preview|\(day)|\(id)".utf8 { hash = (hash ^ UInt64(byte)) &* 0x100000001b3 }
        return hash
    }
}
