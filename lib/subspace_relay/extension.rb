# frozen_string_literal: true

module SubspaceRelay
  # The reader of one feed namespace. While an entry becomes an item, every
  # extension whose namespace the entry uses gets to add to the item's
  # fields; an entry with no known namespace becomes a plain item.
  #
  # A subclass sets #namespace and implements #apply:
  #
  #   class Rating < SubspaceRelay::Extension
  #     def namespace = "https://example.org/ns/rating"
  #
  #     def apply(entry, fields)
  #       stars = child_text(entry, "stars")
  #       fields[:extra]["stars"] = stars.to_i if stars
  #     end
  #   end
  class Extension
    # The namespace URI this extension reads.
    def namespace
      raise NotImplementedError, "#{self.class} has no namespace"
    end

    # Adds to +fields+ (the keyword arguments of SubspaceRelay::Item, a Hash
    # with Symbol keys, +extra+ and +media+ already present) what +entry+ (a
    # SubspaceRelay::Feed::Entry) carries in #namespace.
    def apply(entry, fields)
      raise NotImplementedError, "#{self.class} does not apply"
    end

    # Whether +entry+ has any element in #namespace.
    def applies_to?(entry)
      entry.element.elements.any? { |e| in_namespace?(e) } ||
        entry.element.attributes.each_attribute.any? { |a| a.namespace == namespace }
    end

    # Whether +element+ or one of its children is in #namespace.
    def in_namespace?(element)
      element.namespace == namespace || element.elements.any? { |e| in_namespace?(e) }
    end

    # The children of +element+ (an entry's REXML element by default) named
    # +name+ in #namespace.
    def children(element, name)
      element.elements.select { |e| e.name == name && e.namespace == namespace }
    end

    # The stripped text of the first child named +name+ in #namespace, or
    # +nil+. +element+ is a REXML element or a SubspaceRelay::Feed::Entry.
    def child_text(element, name)
      element = element.element if element.respond_to?(:element)
      value = children(element, name).first&.texts&.map(&:value)&.join&.strip
      value.nil? || value.empty? ? nil : value
    end

    # The texts of every child named +name+ in #namespace.
    def child_texts(element, name)
      element = element.element if element.respond_to?(:element)
      children(element, name).filter_map { |e| e.texts.map(&:value).join.strip.then { |t| t.empty? ? nil : t } }
    end
  end
end
