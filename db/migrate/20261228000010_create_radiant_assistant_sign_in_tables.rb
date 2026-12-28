# For connecting an AI app by signing in. The columns are Doorkeeper's, in
# tables of the assistant's own.
class CreateRadiantAssistantSignInTables < ActiveRecord::Migration[8.0]
  def change
    create_table :radiant_assistant_apps do |t|
      t.string :name, null: false
      t.string :uid, null: false, index: { unique: true }
      t.string :secret, null: false
      t.text :redirect_uri, null: false
      t.string :scopes, null: false, default: ""
      t.boolean :confidential, null: false, default: false
      t.datetime :client_id_metadata_materialized_at
      t.timestamps
    end

    create_table :radiant_assistant_grants do |t|
      t.bigint :resource_owner_id, null: false, index: true
      t.bigint :application_id, null: false, index: true
      t.string :token, null: false, index: { unique: true }
      t.integer :expires_in, null: false
      t.text :redirect_uri, null: false
      t.string :scopes, null: false, default: ""
      t.string :code_challenge
      t.string :code_challenge_method
      t.text :resource
      t.bigint :access_token_id, index: true
      t.datetime :created_at, null: false
      t.datetime :revoked_at
    end

    create_table :radiant_assistant_passes do |t|
      t.bigint :resource_owner_id, index: true
      t.bigint :application_id, null: false, index: true
      t.string :token, null: false, index: { unique: true }
      t.string :refresh_token, index: { unique: true }
      t.string :previous_refresh_token, null: false, default: ""
      t.string :refresh_token_scopes
      t.datetime :refresh_token_revoked_at
      t.integer :expires_in
      t.string :scopes
      t.text :resource
      t.datetime :created_at, null: false
      t.datetime :revoked_at
    end
  end
end
