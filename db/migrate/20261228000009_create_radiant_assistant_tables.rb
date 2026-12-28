# Who has connected an assistant, and what it has looked up.
class CreateRadiantAssistantTables < ActiveRecord::Migration[8.0]
  def change
    create_table :radiant_assistant_connections do |t|
      t.integer :user_id, null: false, index: true
      t.string :name, limit: 60, null: false
      t.string :token_digest, limit: 64, null: false, index: { unique: true }
      t.string :password_stamp, limit: 64, null: false
      t.boolean :can_suggest, null: false, default: false
      t.datetime :last_used_at
      t.timestamps
    end

    create_table :radiant_assistant_uses do |t|
      t.integer :connection_id, index: true
      t.integer :user_id, index: true
      t.string :connection_name, limit: 200, null: false
      t.string :ability, limit: 128, null: false
      t.string :subject, limit: 200
      t.datetime :created_at, null: false, index: true
    end
  end
end
