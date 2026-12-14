# frozen_string_literal: true

class CreateEventParticipations < ActiveRecord::Migration[8.1]
  def change
    add_column :events, :participants_count, :integer, default: 0, null: false

    create_table :event_participations do |t|
      t.references :event, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.string :uri

      t.timestamps
    end

    add_index :event_participations, [:event_id, :account_id], unique: true
    add_index :event_participations, :uri, unique: true, where: 'uri IS NOT NULL'
  end
end
