/// Where the person is: the page of the menu, and what is open on top of it under "Listen" and under "Mehr". Every page
/// keeps its own place while another one is looked at.
struct AppNavigation: Equatable {
    var tab: Route = .start
    /// The open list, empty at the overview.
    var listPath: [CustomList] = []
    /// The open page under "Mehr", empty at "Mehr" itself.
    var morePath: [Route] = []

    /// Opens a page from anywhere. A page that lives under "Mehr" opens there, with the way back to "Mehr".
    mutating func open(_ route: Route) {
        tab = route.tab
        if route != route.tab { morePath = [route] }
    }

    /// A tap in the menu. The page that is open already goes back to its beginning, as everywhere in iOS; any other
    /// page shows what it showed last. Returns true if the page was open already.
    @discardableResult
    mutating func select(_ route: Route) -> Bool {
        guard route == tab else {
            tab = route
            return false
        }
        switch route {
        case .lists: listPath = []
        case .more: morePath = []
        default: break
        }
        return true
    }
}
