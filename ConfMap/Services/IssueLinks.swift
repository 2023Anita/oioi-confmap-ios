// OiOi ConfMap · prefilled GitHub issue forms in the open data repo (2023Anita/oioi-confmap).
import Foundation

enum IssueLinks {
    static let repo = "https://github.com/2023Anita/oioi-confmap/issues/new"

    static func dataError(_ c: Conference?) -> URL {
        var items = [URLQueryItem(name: "template", value: "data-error.yml"),
                     URLQueryItem(name: "title", value: "[data] \(c?.displayName ?? "")")]
        if let c {
            items.append(URLQueryItem(name: "conference", value: "\(c.id) · \(c.url ?? "")"))
        }
        return make(items)
    }

    static func newConference() -> URL {
        make([URLQueryItem(name: "template", value: "new-conference.yml"), URLQueryItem(name: "title", value: "[new] ")])
    }

    private static func make(_ items: [URLQueryItem]) -> URL {
        var u = URLComponents(string: repo)!
        u.queryItems = items
        return u.url ?? URL(string: repo)!
    }
}
