require "test_helper"

class LostItemTest < ActiveSupport::TestCase
  setup do
    @staff = Staff.create!(username: "model_test_staff", password: "password123", role: "staff")
  end

  def build_lost_item(attrs = {})
    png_bytes = [
      137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82,
      0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137,
      0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 0, 1, 0, 0, 5, 0, 1,
      13, 10, 45, 180, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130
    ].pack("C*")
    item = LostItem.new({ status: "受け取り前", staff: @staff }.merge(attrs))
    item.photo.attach(io: StringIO.new(png_bytes), filename: "sample.png", content_type: "image/png")
    item
  end

  test "matching_missing_reports orders candidates by match score" do
    best_match = MissingReport.create!(
      name: "黒い傘",
      lost_place: "1号館 102教室",
      category: "傘",
      feature: "赤いテープ付き"
    )
    partial_match = MissingReport.create!(
      name: "ノート",
      lost_place: "1号館 105教室",
      category: "文房具",
      feature: "青い表紙"
    )
    unrelated = MissingReport.create!(
      name: "腕時計",
      lost_place: "4号館 401教室",
      category: "時計",
      feature: "銀色"
    )

    lost_item = build_lost_item(
      name: "黒い傘",
      found_place: "1号館 101教室",
      category: "傘",
      feature: "赤いテープ"
    )
    lost_item.save!

    matches = lost_item.matching_missing_reports
    assert_equal [best_match, partial_match], matches
    assert_not_includes matches, unrelated
  end
end
