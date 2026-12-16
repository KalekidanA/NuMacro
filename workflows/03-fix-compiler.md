# Workflow 03: fix build and test failures

1. **Get only the errors.** Re-run the failing command from `context/03-build-loop.md` with the `grep` filter. Fix the first error first; later ones are often caused by it.
2. **Open only the file and line named** in the error. Do not re-read unrelated files.

## Common Swift 6 fixes
| Error says | Fix |
|---|---|
| "main actor-isolated ... cannot be referenced from a nonisolated context" | Mark the caller `@MainActor`, or `await` the call from an async context. |
| "Sending '...' risks causing data races" / "non-Sendable type" | Make the type a `struct` that conforms to `Sendable`, or keep it inside one actor and pass value copies out. |
| "Static property '...' is not concurrency-safe" | Make it `let`, or mark the type `@MainActor`, or `nonisolated(unsafe)` only with a `// SAFETY:` comment. |
| HealthKit / framework type not Sendable | Wrap calls in an `actor` and convert results to plain value types before returning. |
| SwiftData `@Model` used across actors | Pass `PersistentIdentifier` across, fetch again on the other side. Keep UI work on the main `ModelContext`. |
| "Call to main actor-isolated initializer in a synchronous nonisolated context" (tests) | Mark the test class or method `@MainActor`. |

## Project-level errors
| Error says | Fix |
|---|---|
| "Multiple commands produce .../Info.plist" | A stray `Info.plist` is inside `Sources/`. Delete it and set keys via `INFOPLIST_KEY_*` in `project.yml` (we use `GENERATE_INFOPLIST_FILE: YES`). |
| "Multiple commands produce" any other file | Two files share a name, or a resource is listed twice in `project.yml`. Rename or remove the duplicate. |
| "Cannot find 'X' in scope" after adding files | Run `xcodegen generate` again. |
| Entitlement / capability errors | Fix the `entitlements:` block in `project.yml`, regenerate. Never edit `.pbxproj`. |
| "No such module 'XCTest'" in app target | A test file sits under `Sources/`. Move it to `Tests/`. |
| Signing errors in CLI builds | Keep `CODE_SIGNING_ALLOWED=NO` for simulator builds. Signing is Kal's step in Xcode. |

3. **Re-run the whole loop** from `xcodegen generate`. Repeat until it passes.
4. **If stuck after 3 attempts on the same error:** stop, write the exact error, what you tried and your best guess into `state/progress.md` under "Known issues", and tell Kal in two lines.
