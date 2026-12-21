package commonmark4cj.autolink

/**
 * The types of strings that can be automatically turned into links.
 */
public enum AutolinkType <: Equatable<AutolinkType> & Hashable & ToString {
    /**
     * URL with a scheme, such as an http URL
     */
    | URL
    /**
     * Email address with a local part and a domain
     */
    | EMAIL
    /**
     * URL starting with "www."
     */
    | WWW

    public operator func ==(other: AutolinkType): Bool {
        match ((this, other)) {
            case (URL, URL) => true
            case (EMAIL, EMAIL) => true
            case (WWW, WWW) => true
            case _ => false
        }
    }

    public func hashCode(): Int {
        match (this) {
            case URL => 0
            case EMAIL => 1
            case WWW => 2
        }
    }

    public func toString(): String {
        match (this) {
            case URL => "URL"
            case EMAIL => "EMAIL"
            case WWW => "WWW"
        }
    }
}
