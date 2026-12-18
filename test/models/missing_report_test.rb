require "test_helper"

class MissingReportTest < ActiveSupport::TestCase
  test "assigns monotonically increasing code and does not reuse deleted code" do
    first = MissingReport.create!(name: "鍵", lost_place: "1号館 101教室")
    second = MissingReport.create!(name: "傘", lost_place: "2号館 201教室")

    assert_equal first.code + 1, second.code

    deleted_code = second.code
    second.destroy!

    third = MissingReport.create!(name: "財布", lost_place: "3号館 301教室")
    assert_equal deleted_code + 1, third.code
  end

  test "purge_expired! deletes reports older than 120 days with their deletion requests" do
    expired_report = MissingReport.create!(name: "古い傘", lost_place: "屋外")
    expired_report.update_column(:created_at, 120.days.ago - 1.minute)
    DeletionRequest.create!(missing_report: expired_report, student_number: "1234567890", name: "山田 太郎")

    active_report = MissingReport.create!(name: "最近の傘", lost_place: "屋外")
    active_report.update_column(:created_at, 119.days.ago)

    MissingReport.purge_expired!

    assert_not MissingReport.exists?(expired_report.id)
    assert_equal 0, DeletionRequest.where(missing_report_id: expired_report.id).count
    assert MissingReport.exists?(active_report.id)
  end
end
