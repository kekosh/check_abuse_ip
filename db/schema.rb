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

ActiveRecord::Schema[8.1].define(version: 2026_12_03_000003) do
  create_table "check_results", force: :cascade do |t|
    t.integer "check_run_id", null: false
    t.string "ip_address", null: false
    t.integer "abuse_score"
    t.string "status", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["check_run_id", "abuse_score"], name: "index_check_results_on_check_run_id_and_abuse_score"
    t.index ["check_run_id", "status"], name: "index_check_results_on_check_run_id_and_status"
    t.index ["check_run_id"], name: "index_check_results_on_check_run_id"
  end

  create_table "check_runs", force: :cascade do |t|
    t.string "status", default: "pending", null: false
    t.string "source_filename"
    t.integer "total_rows", default: 0, null: false
    t.integer "unique_ip_count", default: 0, null: false
    t.integer "whitelisted_count", default: 0, null: false
    t.integer "private_ip_count", default: 0, null: false
    t.integer "invalid_ip_count", default: 0, null: false
    t.integer "api_target_count", default: 0, null: false
    t.integer "processed_count", default: 0, null: false
    t.text "error_message"
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_check_runs_on_created_at"
  end

  create_table "whitelist_entries", force: :cascade do |t|
    t.string "ip_or_cidr", null: false
    t.string "memo"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ip_or_cidr"], name: "index_whitelist_entries_on_ip_or_cidr", unique: true
  end

  add_foreign_key "check_results", "check_runs", on_delete: :cascade
end
