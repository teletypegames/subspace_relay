# frozen_string_literal: true

module SubspaceRelay
  # Where a relay keeps its items, the cursors of its sources and their
  # fetch log. A store implements the methods of Stores::Memory.
  module Stores
    # A store in memory: for tests and for a relay that may forget
    # everything on restart. Thread-safe.
    class Memory
      # An empty store.
      def initialize
        @items = {}
        @cursors = {}
        @logs = {}
        @lock = Mutex.new
      end

      # Stores +item+ under its id. Returns +:created+, +:updated+ or
      # +:unchanged+ (same content already there; nothing written).
      def upsert(item)
        @lock.synchronize do
          old = @items[item.id]
          next :unchanged if item.same_content?(old)

          @items[item.id] = item
          old ? :updated : :created
        end
      end

      # The item with +id+, or +nil+.
      def find(id) = @lock.synchronize { @items[id.to_s] }

      # The SubspaceRelay::Page of items +query+ (a SubspaceRelay::Query)
      # selects.
      def page(query)
        matching = @lock.synchronize { @items.values }.select { |item| query.admits?(item) }
        sorted = matching.sort_by { |item| [ item.published_at, item.id ] }.reverse
        items = sorted.first(query.limit)
        more = sorted.size > query.limit
        Page.new(items: items, next_position: more ? Query::Position.of(items.last) : nil)
      end

      # The number of items from source +key+.
      def count(key) = @lock.synchronize { @items.values.count { |item| item.source == key.to_s } }

      # The cursor saved for source +key+, an empty Hash at first.
      def cursor(key) = @lock.synchronize { (@cursors[key.to_s] || {}).dup }

      # Saves +cursor+ (a Hash with String keys) for source +key+.
      def save_cursor(key, cursor) = @lock.synchronize { @cursors[key.to_s] = cursor.dup }

      # The fetch log of source +key+ (see SubspaceRelay::Relay#status), an
      # empty Hash at first.
      def log(key) = @lock.synchronize { (@logs[key.to_s] || {}).dup }

      # Saves the fetch log +log+ of source +key+.
      def save_log(key, log) = @lock.synchronize { @logs[key.to_s] = log.dup }
    end
  end
end
