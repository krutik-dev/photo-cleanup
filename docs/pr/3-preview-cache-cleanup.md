# PR 3: Previews are deleted when they are no longer needed (`preview-cache-cleanup`)

## Core changes

- **Why.** A preview is a JPEG made the first time a photo is shown large (`<id>.mid.jpg` at
  1,280 px, `<id>.jpg` at 2,400 px for HEIC, RAW and video). Nothing ever deleted one. On a library
  of 1,161 photos, one review session left 917 previews, 650 MB of the app's 780 MB.
- **A group marked reviewed loses its previews.**
- **A full clean-up empties the folder's previews.**
- **A preview older than 7 days is deleted** when the app starts and when a folder is opened.
- **Previews of a library that no longer exists are deleted** when the app starts.
- Thumbnails and the database are never touched. A photo looked at again gets a new preview.

## Entry point: the three moments previews are deleted

```mermaid
flowchart TD
    A["POST /api/reviewed, reviewed: true"] --> SR["Catalog.setReviewed"]
    D["cleanUp(duplicatesOnly: true)"] --> SR
    SR -->|"ids the library knows"| RP["Library.removePreviews(of:)"]
    C["cleanUp()"] --> RA["Library.removeAllPreviews()"]
    L["Workspace.init (the app starts)"] --> SW["Workspace.sweepPreviews"]
    SW -->|"every library"| OLD["Library.removePreviews(in:olderThan:now:)"]
    SW -->|"previewsRoot is set"| ORPH["delete folders of libraries that are gone"]
    O["Workspace.open(id:)"] --> OLD
    S["Analyzer.save (the file changed)"] --> RP
```

- [PreviewCache.swift](../../Core/Sources/PhotoCleanupCore/Store/PreviewCache.swift): new. The three ways to delete, `previewMaxAge` (7 days) and `previewsDir(forLibraryAt:)`.
- [Catalog.swift](../../Core/Sources/PhotoCleanupCore/Catalog/Catalog.swift): `setReviewed` deletes the previews of the photos it marked.
- [FileSteps.swift](../../Core/Sources/PhotoCleanupCore/Catalog/FileSteps.swift): `cleanUp` empties the previews unless it is "duplicates only".
- [Workspace.swift](../../Core/Sources/PhotoCleanupCore/App/Workspace.swift): `sweepPreviews`, called from `init`; the age rule again in `open(id:)`.
- [Library.swift](../../Core/Sources/PhotoCleanupCore/Store/Library.swift), [Analyzer.swift](../../Core/Sources/PhotoCleanupCore/Analyzer/Analyzer.swift): use the new functions in place of their own copies of the rule.

Key decisions:

- **"The folder is done" is the clean-up step of Finish.** It is the one action that says so.
  "Every group is reviewed" would add nothing: those groups have lost their previews already.
- **Age is counted from when the preview was written**, not from when it was last shown. A preview
  is written once, so the file's modification date is that moment and needs no bookkeeping.
- **The previews folder stays when it is emptied.** `preview()` writes into it without creating it.
- **Only ids the library knows become file names.** `setReviewed` filters the ids before anything
  is deleted, so `../../library` or an id of another library deletes nothing.
- **Leftover folders are only looked for under `Library.previewsRoot`** (the app's caches folder).
  When previews sit next to the library (command line tool, tests) there is nothing to mistake.
- **No size limit and no setting.** With the three rules the cache holds the previews of
  unreviewed groups looked at in the last 7 days, plus photos with no look-alike looked at since
  the last clean-up.
- Known limit: showing a reviewed group again (or a collection cover from one) makes its previews
  again; they wait for the next clean-up or 7 days.

## Tests

- [PreviewCacheTests.swift](../../Core/Tests/PhotoCleanupCoreTests/PreviewCacheTests.swift): the three ways to delete, the 7-day boundary (8 days and 7 days + 1 s go, 6 days 23 h stays), a folder that does not exist.
- [RouterTests.swift](../../Core/Tests/PhotoCleanupCoreTests/RouterTests.swift): marking reviewed through `/api/reviewed` deletes those previews only, and the next `/mid` makes one again; taking the mark off or an unknown id deletes nothing.
- [FileStepsTests.swift](../../Core/Tests/PhotoCleanupCoreTests/FileStepsTests.swift): a full clean-up empties the previews and a kept photo gets a new one; "duplicates only" keeps the others.
- [AppRouterTests.swift](../../Core/Tests/PhotoCleanupCoreTests/AppRouterTests.swift): the sweep at start, the folder of a library that is gone, the sweep on open; thumbnails and `library.sqlite` stay.

125 tests pass (114 before). The end-to-end run on a scratch folder is in `tasks/todo.md` under
Review (2026-12-20).

## After the merge

Release 0.3.1 (`scripts/make-dmg.sh --public`), so the Update button of an installed 0.3.0 has
something to find.
