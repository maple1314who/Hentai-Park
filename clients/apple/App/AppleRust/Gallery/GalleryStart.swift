extension GalleryCatalog {
    func initial(chapterID: String?, page: Int?) -> GalleryPageRef? {
        let chapter = chapters.first { chapter in
            if let chapterID { return chapter.id == chapterID }
            return !chapter.pages.isEmpty
        }
        guard let chapter, !chapter.pages.isEmpty else { return nil }
        let number = min(chapter.pages.count, max(1, page ?? 1))
        return GalleryPageRef(chapterID: chapter.id, pageID: chapter.pages[number - 1].id)
    }
}
