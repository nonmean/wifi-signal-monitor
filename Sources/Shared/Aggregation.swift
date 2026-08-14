import Foundation

enum Aggregation {
    /// Average samples into fixed-width time buckets anchored at `windowStart`.
    /// Returns one `SeriesPoint` per non-empty bucket (bucket midpoint time).
    static func series(from samples: [SignalSample],
                       windowStart: TimeInterval,
                       bucketSeconds: TimeInterval,
                       now: TimeInterval = Date().timeIntervalSince1970) -> [SeriesPoint] {
        guard !samples.isEmpty, bucketSeconds > 0 else { return [] }
        let bucketCount = max(1, Int(ceil((now - windowStart) / bucketSeconds)))
        var sums = [Double](repeating: 0, count: bucketCount)
        var counts = [Int](repeating: 0, count: bucketCount)
        var seen = Set<Int>()

        for s in samples {
            guard let r = s.rssi, r < 0 else { continue }
            let idx = min(bucketCount - 1, max(0, Int(floor((s.t - windowStart) / bucketSeconds))))
            sums[idx] += Double(r)
            counts[idx] += 1
            seen.insert(idx)
        }

        var out: [SeriesPoint] = []
        for i in seen.sorted() where counts[i] > 0 {
            let mid = windowStart + (Double(i) + 0.5) * bucketSeconds
            out.append(SeriesPoint(t: mid, rssi: Int((sums[i] / Double(counts[i])).rounded())))
        }
        return out
    }

    static func stats(from samples: [SignalSample]) -> SignalStats {
        let vals = samples.compactMap { $0.rssi }.filter { $0 < 0 }
        guard !vals.isEmpty else { return .empty }
        let mn = vals.min()!
        let mx = vals.max()!
        let avg = Int((Double(vals.reduce(0, +)) / Double(vals.count)).rounded())
        return SignalStats(min: mn, max: mx, avg: avg, count: vals.count)
    }

    /// Reduce a series to at most `maxPoints` points by averaging chunks.
    static func downsample(_ points: [SeriesPoint], to maxPoints: Int) -> [SeriesPoint] {
        guard points.count > maxPoints, maxPoints > 0 else { return points }
        let chunk = Int(ceil(Double(points.count) / Double(maxPoints)))
        var out: [SeriesPoint] = []
        var i = 0
        while i < points.count {
            let end = min(i + chunk, points.count)
            let slice = points[i..<end]
            let avg = Int((Double(slice.reduce(0) { $0 + $1.rssi }) / Double(slice.count)).rounded())
            out.append(SeriesPoint(t: slice[slice.startIndex].t, rssi: avg))
            i = end
        }
        return out
    }
}
