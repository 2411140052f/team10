class AddHandoverDetailsToLostItems < ActiveRecord::Migration[8.1]
  def change
    add_column :lost_items, :recipient_student_number, :string
    add_column :lost_items, :recipient_name, :string
    add_reference :lost_items, :handed_over_by_staff, foreign_key: { to_table: :staffs }
  end
end
