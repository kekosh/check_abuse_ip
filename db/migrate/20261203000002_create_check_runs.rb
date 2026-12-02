# frozen_string_literal: true

class CreateCheckRuns < ActiveRecord::Migration[8.1]
  def change
    create_table :check_runs do |t|
      t.string :status, null: false, default: "pending"
      t.string :source_filename
      t.integer :total_rows, null: false, default: 0
      t.integer :unique_ip_count, null: false, default: 0
      t.integer :whitelisted_count, null: false, default: 0
      t.integer :private_ip_count, null: false, default: 0
      t.integer :invalid_ip_count, null: false, default: 0
      t.integer :api_target_count, null: false, default: 0
      t.integer :processed_count, null: false, default: 0
      t.text :error_message
      t.datetime :started_at
      t.datetime :completed_at

      t.timestamps
    end

    add_index :check_runs, :created_at
  end
end
