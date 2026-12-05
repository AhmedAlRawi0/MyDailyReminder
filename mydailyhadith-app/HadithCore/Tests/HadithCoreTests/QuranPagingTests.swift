import HadithCore
import Testing

@Test func everyMadaniPageBelongsToExactlyOneGroup() {
    let spread = QuranPaging(pageCount: 604, spreads: true)
    #expect(spread.count == 302)
    #expect(spread.pages(in: 0) == 0..<2)
    #expect(spread.pages(in: 1) == 2..<4)
    #expect(spread.pages(in: spread.count - 1) == 602..<604)
    for spreads in [true, false] {
        let paging = QuranPaging(pageCount: 604, spreads: spreads)
        let groups = (0..<paging.count).map(paging.pages(in:))
        #expect(groups.flatMap { $0 } == Array(0..<604))
        for page in 0..<604 {
            #expect(paging.pages(in: paging.group(for: page)).contains(page))
        }
    }
}
