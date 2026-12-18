class CodeSequence < ApplicationRecord
  validates :name, presence: true, uniqueness: true

  def self.next_value_for(sequence_name, fallback_max: 0)
    transaction(requires_new: true) do
      sequence = lock.find_by(name: sequence_name)
      sequence ||= create!(name: sequence_name, last_value: fallback_max.to_i)

      next_val = [sequence.last_value, fallback_max.to_i].max + 1
      sequence.update!(last_value: next_val)
      next_val
    end
  rescue ActiveRecord::RecordNotUnique
    retry
  end
end
