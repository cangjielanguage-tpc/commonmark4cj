package commonmark4cj.commonmark

import std.collection.*

/**
 * Sanitizes urls for img and a elements by whitelisting protocols. This is intended to prevent XSS
 * payloads like [Click this totally safe url](javascript:document.xss=true;)
 *
 * <p>Implementation based on
 * github.com/OWASP/java-html-sanitizer/blob/f07e44b034a45d94d6fd010279073c38b6933072/src/main/java/org/owasp/html/FilterUrlByProtocolAttributePolicy.java
 */
public interface UrlSanitizer {
    /**
     * Sanitize a url for use in the href attribute of a {@link Link}.
     *
     * @param url Link to sanitize
     * @return Sanitized link
     */
    func sanitizeLinkUrl(url: String): String

    /**
     * Sanitize a url for use in the src attribute of a {@link Image}.
     *
     * @param url Link to sanitize
     * @return Sanitized link {@link Image}
     */
    func sanitizeImageUrl(url: String): String
}

/**
 * Allows http, https, mailto, and data protocols for url. Also allows protocol relative urls, and
 * relative urls. Implementation based on
 * github.com/OWASP/java-html-sanitizer/blob/f07e44b034a45d94d6fd010279073c38b6933072/src/main/java/org/owasp/html/FilterUrlByProtocolAttributePolicy.java
 */
public class DefaultUrlSanitizer <: UrlSanitizer {
    private let protocols: HashSet<String>

    public init() {
        this.protocols = HashSet<String>()
        for (protocol in ["http", "https", "mailto", "data"]) {
            this.protocols.add(protocol)
        }
    }

    /**
     * Create a sanitizer allowing the given protocols.
     *
     * Protocols are stored as given, matching upstream `new HashSet<>(protocols)`. The protocol of
     * the url is lowercased before the lookup, so callers should pass lowercase protocol names;
     * a protocol given in uppercase will never match.
     */
    public init(protocols: Collection<String>) {
        this.protocols = HashSet<String>()
        for (protocol in protocols) {
            this.protocols.add(protocol)
        }
    }

    public func sanitizeLinkUrl(url: String): String {
        let stripped: String = stripHtmlSpaces(url)
        for (i in 0..stripped.size) {
            let c: Byte = stripped[i]
            if (c == b'/' || c == b'#' || c == b'?') {
                // No protocol.
                return stripped
            }
            if (c == b':') {
                let protocol: String = stripped[..i].toLower()
                if (!protocols.contains(protocol)) {
                    return ""
                }
                return stripped
            }
        }
        return stripped
    }

    public func sanitizeImageUrl(url: String): String {
        return sanitizeLinkUrl(url)
    }

    private func stripHtmlSpaces(s: String): String {
        var start: Int64 = 0
        var end: Int64 = s.size
        while (end > start && isHtmlSpace(s[end - 1])) {
            end--
        }
        while (start < end && isHtmlSpace(s[start])) {
            start++
        }
        if (start == 0 && end == s.size) {
            return s
        }
        return s[start..end]
    }

    private func isHtmlSpace(ch: Byte): Bool {
        return ch == b' ' || ch == b'\t' || ch == b'\n' || ch == UInt8(0x0C) || ch == b'\r'
    }
}
