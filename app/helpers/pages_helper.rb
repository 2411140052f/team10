module PagesHelper
  PLACE_AREAS = [
    "屋外",
    "食堂,familymart",
    "1号館",
    "2号館",
    "3号館",
    "4号館"
  ].freeze

  def place_areas
    PLACE_AREAS
  end

  def split_place(value)
    text = value.to_s.strip
    return [nil, ""] if text.blank?

    matched_area = PLACE_AREAS.find { |area| text == area || text.start_with?("#{area} ") }
    if matched_area
      detail = text.delete_prefix(matched_area).strip
      [matched_area, detail]
    else
      [nil, text]
    end
  end
end
