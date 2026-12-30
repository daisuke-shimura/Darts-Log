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

ActiveRecord::Schema[7.0].define(version: 2026_12_30_063728) do
  create_table "darts", force: :cascade do |t|
    t.integer "record_round_id"
    t.integer "game_round_id"
    t.integer "segment", null: false
    t.integer "multiplier", null: false
    t.integer "number", null: false
    t.integer "absolute_r"
    t.decimal "absolute_0", precision: 6, scale: 3
    t.integer "index_r"
    t.integer "index_n"
    t.integer "target"
    t.boolean "bounce_out", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_round_id"], name: "index_darts_on_game_round_id"
    t.index ["record_round_id"], name: "index_darts_on_record_round_id"
    t.check_constraint "(record_round_id IS NOT NULL AND game_round_id IS NULL) OR (record_round_id IS NULL AND game_round_id IS NOT NULL)", name: "check_darts_parent"
  end

  create_table "game_rounds", force: :cascade do |t|
    t.integer "game_id", null: false
    t.integer "score"
    t.integer "mark"
    t.integer "hit", default: 0, null: false
    t.float "range"
    t.integer "s_bull", default: 0, null: false
    t.integer "d_bull", default: 0, null: false
    t.boolean "low_ton", default: false, null: false
    t.boolean "hat_trick", default: false, null: false
    t.boolean "three_in_a_bed", default: false, null: false
    t.boolean "high_ton", default: false, null: false
    t.boolean "ton80", default: false, null: false
    t.boolean "white_horse", default: false, null: false
    t.boolean "three_in_the_black", default: false, null: false
    t.boolean "bust", default: false, null: false
    t.float "gravity_center_x"
    t.float "gravity_center_y"
    t.float "gravity_distance_ave"
    t.float "gravity_distance_max"
    t.float "distance_ave"
    t.float "variance_x"
    t.float "variance_y"
    t.float "covariance"
    t.float "area"
    t.float "circle_center_x"
    t.float "circle_center_y"
    t.float "circle_radius"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_id"], name: "index_game_rounds_on_game_id"
  end

  create_table "games", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "number", null: false
    t.integer "kind", null: false
    t.integer "start_score"
    t.float "stats"
    t.integer "score"
    t.integer "turn_number"
    t.boolean "finished", default: false, null: false
    t.integer "sample_number"
    t.integer "sample_target"
    t.float "gravity_center_x"
    t.float "gravity_center_y"
    t.float "gravity_distance_ave"
    t.float "gravity_distance_max"
    t.float "variance_x"
    t.float "variance_y"
    t.float "covariance"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.float "range"
    t.integer "options", default: 0, null: false
    t.integer "condition", default: 0, null: false
    t.index ["user_id"], name: "index_games_on_user_id"
  end

  create_table "record_rounds", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "number", null: false
    t.integer "score"
    t.integer "hit", default: 0, null: false
    t.float "range"
    t.integer "s_bull", default: 0, null: false
    t.integer "d_bull", default: 0, null: false
    t.boolean "low_ton", default: false, null: false
    t.boolean "hat_trick", default: false, null: false
    t.boolean "three_in_a_bed", default: false, null: false
    t.boolean "high_ton", default: false, null: false
    t.boolean "ton80", default: false, null: false
    t.boolean "white_horse", default: false, null: false
    t.boolean "three_in_the_black", default: false, null: false
    t.float "gravity_center_x"
    t.float "gravity_center_y"
    t.float "gravity_distance_ave"
    t.float "gravity_distance_max"
    t.float "distance_ave"
    t.float "variance_x"
    t.float "variance_y"
    t.float "covariance"
    t.float "area"
    t.float "circle_center_x"
    t.float "circle_center_y"
    t.float "circle_radius"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "condition", default: 0, null: false
    t.index ["user_id"], name: "index_record_rounds_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.integer "gender"
    t.date "birthday"
    t.string "experience"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "initial"
  end

  add_foreign_key "darts", "game_rounds"
  add_foreign_key "darts", "record_rounds"
  add_foreign_key "game_rounds", "games"
  add_foreign_key "games", "users"
  add_foreign_key "record_rounds", "users"
end
