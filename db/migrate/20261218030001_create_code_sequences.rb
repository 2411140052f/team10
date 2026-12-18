class CreateCodeSequences < ActiveRecord::Migration[8.1]
  def change
    create_table :code_sequences do |t|
      t.string :name, null: false
      t.integer :last_value, null: false, default: 0

      t.timestamps
    end

    add_index :code_sequences, :name, unique: true

    reversible do |dir|
      dir.up do
        max_code = select_value("SELECT COALESCE(MAX(code), 0) FROM missing_reports").to_i
        execute <<~SQL.squish
          INSERT INTO code_sequences (name, last_value, created_at, updated_at)
          VALUES ('missing_reports', #{max_code}, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
        SQL
      end
    end
  end
end
