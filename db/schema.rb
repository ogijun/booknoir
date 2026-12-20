# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_18_140300) do
  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "authors", force: :cascade do |t|
    t.string "name", null: false
    t.string "name_kana"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_authors_on_name", unique: true
  end

  create_table "authorships", force: :cascade do |t|
    t.integer "book_id", null: false
    t.integer "author_id", null: false
    t.integer "position", null: false
    t.string "role"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_authorships_on_author_id"
    t.index ["book_id", "position"], name: "index_authorships_on_book_id_and_position", unique: true
    t.index ["book_id"], name: "index_authorships_on_book_id"
  end

  create_table "books", force: :cascade do |t|
    t.string "isbn13", null: false
    t.string "isbn10"
    t.string "title", null: false
    t.string "subtitle"
    t.string "volume"
    t.string "publisher"
    t.date "published_on"
    t.string "published_text"
    t.integer "pages"
    t.string "language"
    t.text "description"
    t.string "binding"
    t.date "acquired_on"
    t.string "location"
    t.string "status", default: "owned", null: false
    t.text "memo"
    t.string "cover_status", default: "none", null: false
    t.datetime "looked_up_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["isbn13"], name: "index_books_on_isbn13", unique: true
  end

  create_table "cover_assets", force: :cascade do |t|
    t.integer "book_id", null: false
    t.string "kind", null: false
    t.integer "width", null: false
    t.integer "height", null: false
    t.boolean "public", default: false, null: false
    t.string "attribution"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id"], name: "index_cover_assets_on_book_id", unique: true
  end

  create_table "publication_items", force: :cascade do |t|
    t.integer "publication_id", null: false
    t.integer "book_id", null: false
    t.integer "position", default: 0, null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id"], name: "index_publication_items_on_book_id"
    t.index ["publication_id", "book_id"], name: "index_publication_items_on_publication_id_and_book_id", unique: true
    t.index ["publication_id"], name: "index_publication_items_on_publication_id"
  end

  create_table "publications", force: :cascade do |t|
    t.string "title", null: false
    t.string "slug", null: false
    t.text "description"
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_publications_on_slug", unique: true
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "shelves", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_shelves_on_name", unique: true
  end

  create_table "shelvings", force: :cascade do |t|
    t.integer "shelf_id", null: false
    t.integer "book_id", null: false
    t.integer "position", default: 0, null: false
    t.index ["book_id"], name: "index_shelvings_on_book_id"
    t.index ["shelf_id", "book_id"], name: "index_shelvings_on_shelf_id_and_book_id", unique: true
    t.index ["shelf_id"], name: "index_shelvings_on_shelf_id"
  end

  create_table "source_records", force: :cascade do |t|
    t.integer "book_id", null: false
    t.string "source", null: false
    t.string "url"
    t.string "attribution", null: false
    t.json "payload"
    t.datetime "fetched_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id"], name: "index_source_records_on_book_id"
  end

  create_table "taggings", force: :cascade do |t|
    t.integer "tag_id", null: false
    t.integer "book_id", null: false
    t.index ["book_id"], name: "index_taggings_on_book_id"
    t.index ["tag_id", "book_id"], name: "index_taggings_on_tag_id_and_book_id", unique: true
    t.index ["tag_id"], name: "index_taggings_on_tag_id"
  end

  create_table "tags", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_tags_on_name", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "authorships", "authors"
  add_foreign_key "authorships", "books"
  add_foreign_key "cover_assets", "books"
  add_foreign_key "publication_items", "books"
  add_foreign_key "publication_items", "publications"
  add_foreign_key "sessions", "users"
  add_foreign_key "shelvings", "books"
  add_foreign_key "shelvings", "shelves"
  add_foreign_key "source_records", "books"
  add_foreign_key "taggings", "books"
  add_foreign_key "taggings", "tags"

  # Virtual tables defined in this database.
  # Note that virtual tables may not work with other database engines. Be careful if changing database.
  create_virtual_table "books_fts", "fts5", ["title", "subtitle", "authors", "publisher", "memo", "tokenize='trigram'"]
end
