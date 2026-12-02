# frozen_string_literal: true

class CreateCheckResults < ActiveRecord::Migration[8.1]
  def change
    create_table :check_results do |t|
      t.references :check_run, null: false, foreign_key: { on_delete: :cascade }
      t.string :ip_address, null: false
      t.integer :abuse_score
      t.string :status, null: false

      t.timestamps
    end

    add_index :check_results, [ :check_run_id, :abuse_score ]
    add_index :check_results, [ :check_run_id, :status ]
  end
end
