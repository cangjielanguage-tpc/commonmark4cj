package commonmark4cj.github

/**
 * A preset for tables, strikethrough, autolinks, task lists, alerts and footnotes.
 */
public class GitHubExtensions {
    private init() {}

    /**
     * Creates the extensions with their default settings. Use the same list when building the
     * parser and renderer.
     *
     * @return a list of extensions
     */
    public static func create(): ArrayList<Extension> {
        let extensions = ArrayList<Extension>()
        extensions.add(AutolinkExtension.create())
        extensions.add(FootnotesExtension.create())
        extensions.add(AlertsExtension.create())
        extensions.add(StrikethroughExtension.create())
        extensions.add(TablesExtension.create())
        extensions.add(TaskListItemsExtension.create())
        return extensions
    }
}
