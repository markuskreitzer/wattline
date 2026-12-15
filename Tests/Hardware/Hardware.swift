import Foundation

@main struct Hardware {
    static func main() {
        guard let snapshot = Snapshot.read() else {
            fatalError("An internal Mac battery is required for this test")
        }
        precondition((0...100).contains(snapshot.level))
        precondition(snapshot.net?.isFinite == true && snapshot.volts.map { $0 > 0 } == true)
        precondition(snapshot.cycles.map { $0 >= 0 } == true)
        print(
            "Live battery passed ·", snapshot.state, fmt(snapshot.net, signed: true), snapshot.smc ? "SMC" : "registry")
    }
}
