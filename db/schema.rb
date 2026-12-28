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

ActiveRecord::Schema[8.1].define(version: 2026_12_28_230000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "btree_gist"
  enable_extension "pg_catalog.plpgsql"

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

  create_table "cabins", force: :cascade do |t|
    t.string "name", null: false
    t.integer "capacity", null: false
    t.string "location", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "price_per_person_night_cents", null: false
  end

  create_table "call_contacts", force: :cascade do |t|
    t.bigint "cabin_id", null: false
    t.string "name", null: false
    t.string "phone", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cabin_id", "phone"], name: "index_call_contacts_on_cabin_id_and_phone", unique: true
  end

  create_table "friendly_id_slugs", force: :cascade do |t|
    t.string "slug", null: false
    t.integer "sluggable_id", null: false
    t.string "sluggable_type", limit: 50
    t.string "scope"
    t.datetime "created_at"
    t.index ["slug", "sluggable_type", "scope"], name: "index_friendly_id_slugs_on_slug_and_sluggable_type_and_scope", unique: true
    t.index ["slug", "sluggable_type"], name: "index_friendly_id_slugs_on_slug_and_sluggable_type"
    t.index ["sluggable_type", "sluggable_id"], name: "index_friendly_id_slugs_on_sluggable_type_and_sluggable_id"
  end

  create_table "guide_sections", force: :cascade do |t|
    t.string "title", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "notes", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.text "body", null: false
    t.boolean "pinned", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_notes_on_user_id"
  end

  create_table "payments", force: :cascade do |t|
    t.bigint "reservation_id", null: false
    t.integer "amount_cents", null: false
    t.integer "status", default: 0, null: false
    t.string "provider", null: false
    t.string "provider_payment_id"
    t.datetime "paid_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "provider_payment_id"], name: "index_payments_on_provider_and_provider_payment_id", unique: true
    t.index ["reservation_id"], name: "index_payments_on_reservation_id"
    t.index ["reservation_id"], name: "index_payments_one_open_per_reservation", unique: true, where: "(status = ANY (ARRAY[0, 3]))"
    t.index ["reservation_id"], name: "index_payments_one_paid_per_reservation", unique: true, where: "(status = 1)"
    t.check_constraint "(status = 1) = (paid_at IS NOT NULL)", name: "paid_at_matches_status"
    t.check_constraint "amount_cents > 0", name: "amount_cents_positive"
  end

  create_table "photos", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.date "taken_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["taken_on"], name: "index_photos_on_taken_on"
    t.index ["user_id"], name: "index_photos_on_user_id"
  end

  create_table "reservation_companions", force: :cascade do |t|
    t.bigint "reservation_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["reservation_id", "user_id"], name: "index_reservation_companions_on_reservation_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_reservation_companions_on_user_id"
  end

  create_table "reservations", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "cabin_id", null: false
    t.date "check_in", null: false
    t.date "check_out", null: false
    t.integer "status", default: 0, null: false
    t.integer "price_per_person_night_cents", null: false
    t.integer "total_cents", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "extra_guests_count", default: 0, null: false
    t.text "note"
    t.integer "kind", default: 0, null: false
    t.datetime "payment_reminded_at"
    t.datetime "overdue_reminded_at"
    t.datetime "arrival_reminded_at"
    t.datetime "agreed_at"
    t.index ["cabin_id"], name: "index_reservations_on_cabin_id"
    t.index ["user_id"], name: "index_reservations_on_user_id"
    t.check_constraint "check_out > check_in", name: "check_out_after_check_in"
    t.check_constraint "extra_guests_count >= 0 AND extra_guests_count <= 20", name: "extra_guests_count_in_range"
    t.exclusion_constraint "cabin_id WITH =, daterange(check_in, check_out) WITH &&", where: "status <> 1", using: :gist, name: "reservations_no_overlap"
  end

  create_table "solid_errors", force: :cascade do |t|
    t.text "exception_class", null: false
    t.text "message", null: false
    t.text "severity", null: false
    t.text "source"
    t.datetime "resolved_at"
    t.string "fingerprint", limit: 64, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fingerprint"], name: "index_solid_errors_on_fingerprint", unique: true
    t.index ["resolved_at"], name: "index_solid_errors_on_resolved_at"
  end

  create_table "solid_errors_occurrences", force: :cascade do |t|
    t.bigint "error_id", null: false
    t.text "backtrace"
    t.json "context"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["error_id"], name: "index_solid_errors_occurrences_on_error_id"
  end

  create_table "supply_items", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.boolean "done", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_supply_items_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.string "name", null: false
    t.string "phone"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "role", default: 0, null: false
    t.string "invitation_token"
    t.datetime "invitation_created_at"
    t.datetime "invitation_sent_at"
    t.datetime "invitation_accepted_at"
    t.integer "invitation_limit"
    t.string "invited_by_type"
    t.bigint "invited_by_id"
    t.integer "invitations_count", default: 0
    t.string "calendar_token"
    t.datetime "access_revoked_at"
    t.index ["calendar_token"], name: "index_users_on_calendar_token", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["invitation_token"], name: "index_users_on_invitation_token", unique: true
    t.index ["invited_by_id"], name: "index_users_on_invited_by_id"
    t.index ["invited_by_type", "invited_by_id"], name: "index_users_on_invited_by"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "weather_days", force: :cascade do |t|
    t.date "date", null: false
    t.integer "code", null: false
    t.float "temperature_max", null: false
    t.float "temperature_min", null: false
    t.integer "rain_probability"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "details", default: {}, null: false
    t.index ["date"], name: "index_weather_days_on_date", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "call_contacts", "cabins"
  add_foreign_key "notes", "users"
  add_foreign_key "payments", "reservations"
  add_foreign_key "photos", "users"
  add_foreign_key "reservation_companions", "reservations", on_delete: :cascade
  add_foreign_key "reservation_companions", "users"
  add_foreign_key "reservations", "cabins"
  add_foreign_key "reservations", "users"
  add_foreign_key "solid_errors_occurrences", "solid_errors", column: "error_id"
  add_foreign_key "supply_items", "users"
end
