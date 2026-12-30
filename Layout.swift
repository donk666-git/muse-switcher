import CoreGraphics
import Foundation

enum Edge: String, Codable, CaseIterable {
    case top, bottom, left, right
    var vertical: Bool { self == .left || self == .right }
    var title: String {
        switch self {
        case .top: return "顶部横排"
        case .bottom: return "底部横排"
        case .left: return "左侧竖排"
        case .right: return "右侧竖排"
        }
    }

    // Use the proposed frame, before clamping, so the pointer can cross a screen edge.
    static func nearest(to rect: CGRect, in screen: CGRect) -> Edge? {
        let gaps: [(Edge, CGFloat)] = [(.left, rect.minX - screen.minX),
                                      (.right, screen.maxX - rect.maxX),
                                      (.top, screen.maxY - rect.maxY),
                                      (.bottom, rect.minY - screen.minY)]
        return gaps.filter { $0.1 <= 16 }.min { $0.1 < $1.1 }?.0
    }
}

struct Placement: Codable {
    let vertical: Bool
    let edge: Edge?
    // A relative center keeps the position stable when the usable display area changes.
    private let x: CGFloat
    private let y: CGFloat
    static let margin: CGFloat = 8

    init(centeredOn edge: Edge) {
        vertical = edge.vertical
        self.edge = edge
        x = 0.5
        y = 0.5
    }

    init(frame: CGRect, in screen: CGRect, vertical: Bool, edge: Edge?) {
        self.vertical = edge?.vertical ?? vertical
        self.edge = edge
        let x = (frame.midX - screen.minX) / max(1, screen.width)
        let y = (frame.midY - screen.minY) / max(1, screen.height)
        self.x = edge != nil && abs(frame.midX - screen.midX) <= 12 ? 0.5 : x
        self.y = edge != nil && abs(frame.midY - screen.midY) <= 12 ? 0.5 : y
    }

    func frame(size: CGSize, in screen: CGRect) -> CGRect {
        let area = screen.insetBy(dx: Self.margin, dy: Self.margin)
        let dx = area.maxX - size.width
        let dy = area.maxY - size.height
        var left = screen.minX + x * screen.width - size.width / 2
        var bottom = screen.minY + y * screen.height - size.height / 2
        switch edge {
        case .left: left = area.minX
        case .right: left = dx
        case .top: bottom = dy
        case .bottom: bottom = area.minY
        case nil: break
        }
        return CGRect(x: max(area.minX, min(dx, left)).rounded(),
                      y: max(area.minY, min(dy, bottom)).rounded(),
                      width: size.width, height: size.height)
    }
}
