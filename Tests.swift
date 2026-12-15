import Foundation
@main struct Tests {
    static func main() {
        let rows = (0..<5).map { i -> Point in
            let t = 60.0 * Double(i)
            return Point(at:t,stamp:t,level:50,net:12,load:13,watts:25,ac:true,mah:2000+20*i)
        }
        precondition(abs((trend(rows,full:5000) ?? 0) - 24) < 0.001)
        var power = rows
        for i in power.indices {power[i].at = Double(i*2)}
        power[0].net = 4
        precondition(timeAverage(power,key:\.net) == 11)
        var gap = rows
        gap[4].at += 200
        precondition(trend(gap,full:5000) == nil)
        var switched = rows
        switched[3].ac = false
        precondition(trend(switched,full:5000) == nil)
        var duplicate = rows
        for i in duplicate.indices {duplicate[i].stamp = 0}
        precondition(trend(duplicate,full:5000) == nil)
        let f:Fields = ["amp":NSNumber(value:UInt64.max - 1199)]
        precondition(f.num("amp",1000) == -1.2)
        precondition(minutesText(65535) == "—" && minutesText(111) == "1h 51m")
        guard var s = Snapshot.read() else {fatalError("Connect a Mac battery for the live test")}
        print("Live",s.point,s.state,s.etaText)
        s.point.net = -14
        s.displayPower = 5
        s.point.ac = true
        precondition(!s.draining && s.filling)
        s.displayPower = nil
        s.point.ac = false
        s.timeEmpty = 123
        precondition(s.state == "On battery" && s.etaText == "2h 3m left")
        s.point.ac = true
        precondition(s.state == "Draining on AC" && s.eta == nil)
        s.charged = false
        s.point.level = 80
        s.point.net = 0
        precondition(s.state == "Plugged in · idle")
        s.charged = true
        precondition(s.state == "Fully charged")
        s.point.net = 15
        s.timeFull = 65535
        s.osTime = 1200
        precondition(s.filling && s.eta == nil)
        print("Passed")
    }
}
