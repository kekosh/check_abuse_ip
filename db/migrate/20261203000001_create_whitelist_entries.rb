# frozen_string_literal: true

class CreateWhitelistEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :whitelist_entries do |t|
      t.string :ip_or_cidr, null: false
      t.string :memo

      t.timestamps
    end

    add_index :whitelist_entries, :ip_or_cidr, unique: true
  end
end
