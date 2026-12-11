class AddHandedOverAtToLostItems < ActiveRecord::Migration[8.1]
  def change
    add_column :lost_items, :handed_over_at, :datetime
  end
end
