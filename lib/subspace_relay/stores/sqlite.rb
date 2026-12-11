# frozen_string_literal: true

require "json"

module SubspaceRelay
  module Stores
    # A store in one SQLite file (the +sqlite3+ gem, which the host adds to
    # its Gemfile). Creates its tables on first use. Thread-safe within one
    # process.
    class Sqlite
      # The time format of the +published_at+ column: sortable as text.
      TIME_FORMAT = "%Y-%m-%dT%H:%M:%S.%6NZ"

      # A store in the file at +path+ (created when missing). Raises
      # SubspaceRelay::ConfigurationError when the +sqlite3+ gem is missing.
      def initialize(path:)
        begin
          require "sqlite3"
        rescue LoadError
          raise ConfigurationError, "the sqlite store needs the sqlite3 gem"
        end
        @db = SQLite3::Database.new(path.to_s)
        @lock = Mutex.new
        migrate
      end

      # See SubspaceRelay::Stores::Memory#upsert.
      def upsert(item)
        @lock.synchronize do
          old = row_item(@db.get_first_row("SELECT wire FROM items WHERE id = ?", [ item.id ]))
          next :unchanged if item.same_content?(old)

          @db.execute(<<~SQL, [ item.id, item.source, item.kind, item.lang, stamp(item.published_at), JSON.generate(item.to_wire) ])
            INSERT INTO items (id, source, kind, lang, published_at, wire) VALUES (?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET source = excluded.source, kind = excluded.kind, lang = excluded.lang,
              published_at = excluded.published_at, wire = excluded.wire
          SQL
          old ? :updated : :created
        end
      end

      # See SubspaceRelay::Stores::Memory#find.
      def find(id)
        @lock.synchronize { row_item(@db.get_first_row("SELECT wire FROM items WHERE id = ?", [ id.to_s ])) }
      end

      # See SubspaceRelay::Stores::Memory#page.
      def page(query)
        sql, binds = select(query)
        rows = @lock.synchronize { @db.execute(sql, binds) }
        items = rows.first(query.limit).map { |row| row_item(row) }
        Page.new(items: items, next_position: rows.size > query.limit ? Query::Position.of(items.last) : nil)
      end

      # See SubspaceRelay::Stores::Memory#count.
      def count(key)
        @lock.synchronize { @db.get_first_value("SELECT COUNT(*) FROM items WHERE source = ?", [ key.to_s ]) }
      end

      # See SubspaceRelay::Stores::Memory#cursor.
      def cursor(key) = state("cursors", key)

      # See SubspaceRelay::Stores::Memory#save_cursor.
      def save_cursor(key, cursor) = save_state("cursors", key, cursor)

      # See SubspaceRelay::Stores::Memory#log.
      def log(key) = state("logs", key)

      # See SubspaceRelay::Stores::Memory#save_log.
      def save_log(key, log) = save_state("logs", key, log)

      private

      def migrate
        @db.execute_batch(<<~SQL)
          CREATE TABLE IF NOT EXISTS items (id TEXT PRIMARY KEY, source TEXT NOT NULL, kind TEXT NOT NULL,
            lang TEXT, published_at TEXT NOT NULL, wire TEXT NOT NULL);
          CREATE INDEX IF NOT EXISTS items_order ON items (published_at DESC, id DESC);
          CREATE TABLE IF NOT EXISTS cursors (key TEXT PRIMARY KEY, value TEXT NOT NULL);
          CREATE TABLE IF NOT EXISTS logs (key TEXT PRIMARY KEY, value TEXT NOT NULL);
        SQL
      end

      def select(query)
        where = []
        binds = []
        filter_in(where, binds, "kind", query.kinds)
        filter_in(where, binds, "source", query.sources)
        if query.lang
          where << "(lang IS NULL OR lang = ? OR lang LIKE ?)"
          binds.push(query.lang, "#{query.lang}-%")
        end
        if query.since
          where << "published_at > ?"
          binds << stamp(query.since)
        end
        if query.before
          where << "(published_at < ? OR (published_at = ? AND id < ?))"
          binds.push(stamp(query.before.published_at), stamp(query.before.published_at), query.before.id)
        end
        clause = where.empty? ? "" : "WHERE #{where.join(' AND ')}"
        [ "SELECT wire FROM items #{clause} ORDER BY published_at DESC, id DESC LIMIT ?", binds << query.limit + 1 ]
      end

      def filter_in(where, binds, column, values)
        return if values.nil?

        where << (values.empty? ? "0" : "#{column} IN (#{Array.new(values.size, '?').join(', ')})")
        binds.concat(values)
      end

      def stamp(time) = time.utc.strftime(TIME_FORMAT)

      def row_item(row) = row && Item.from_wire(JSON.parse(row.first))

      def state(table, key)
        value = @lock.synchronize { @db.get_first_value("SELECT value FROM #{table} WHERE key = ?", [ key.to_s ]) }
        value ? JSON.parse(value) : {}
      end

      def save_state(table, key, value)
        @lock.synchronize do
          @db.execute("INSERT INTO #{table} (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                      [ key.to_s, JSON.generate(value) ])
        end
      end
    end
  end
end
