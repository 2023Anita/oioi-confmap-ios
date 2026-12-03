// OiOi ConfMap · Live Activity attributes (shared by the app, which starts it locally, and the
// widget extension, which draws it). No push tokens: started/updated/ended only on-device.

import ActivityKit
import Foundation

struct DeadlineActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var deadline: Date
        var kindTitle: String          // localized "摘要" / "Abstract"
        var closed: Bool
    }

    var conferenceId: String
    var name: String                   // "DDW 2027"
    var subtitle: String               // "Digestive Disease Week · Washington DC"
    var countryCode: String?
    var disciplineColor: String        // "#4FF5FF"
    var submissionURL: String?
}
