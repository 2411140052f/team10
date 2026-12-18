require "test_helper"

class PagesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @staff = Staff.create!(username: "test_staff", password: "password123", role: "staff")
  end

  def unlock_staff_login_gate
    post staff_login_gate_url, params: { gate_password: "abcd1234" }
    assert_redirected_to staff_login_url
  end

  def login_as_staff(username: "test_staff", password: "password123")
    unlock_staff_login_gate
    post staff_login_url, params: { username: username, password: password }
  end

  def sample_photo_upload
    png_bytes = [
      137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82,
      0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137,
      0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 0, 1, 0, 0, 5, 0, 1,
      13, 10, 45, 180, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130
    ].pack("C*")
    Rack::Test::UploadedFile.new(StringIO.new(png_bytes), "image/png", original_filename: "sample.png")
  end

  def create_lost_item!(attrs = {})
    item = LostItem.new({ status: "受け取り前", staff: @staff }.merge(attrs))
    item.photo.attach(io: StringIO.new(sample_photo_upload.read), filename: "sample.png", content_type: "image/png")
    item.save!
    item
  end

  test "should get home" do
    get root_url
    assert_response :success
  end

  test "should get missing reports" do
    get missing_reports_url
    assert_response :success
  end

  test "missing report registration limits name and feature to 39 characters" do
    get missing_report_registration_url

    assert_response :success
    assert_select "input[name='missing_report[name]'][maxlength='39']"
    assert_select "textarea[name='missing_report[feature]'][maxlength='39']"
    assert_select "input[name='missing_report[category]']"
    assert_select "input[name='deletion_request[student_number]'][maxlength='10'][inputmode='numeric'][pattern='[0-9]{10}']"
  end

  test "deletion request ID accepts only digits" do
    get missing_report_registration_url

    assert_response :success
    assert_select "input[name='deletion_request[missing_report_code]'][type='text'][inputmode='numeric'][pattern='[0-9]*']"

    report = MissingReport.create!(name: "鍵", lost_place: "教室")
    post deletion_requests_url, params: {
      deletion_request: {
        missing_report_code: "#{report.code}abc",
        student_number: "123456",
        name: "山田 太郎"
      }
    }

    assert_response :unprocessable_entity
    assert_select "p[role='alert']", text: "捜索願IDは数字で入力してください"
    assert_empty DeletionRequest.all
  end

  test "deletion request requires exactly 10 numeric student number digits" do
    report = MissingReport.create!(name: "鍵", lost_place: "教室")

    ["123456789", "12345678901", "12345abc90"].each do |student_number|
      post deletion_requests_url, params: {
        deletion_request: {
          missing_report_code: report.code,
          student_number: student_number,
          name: "山田 太郎"
        }
      }

      assert_response :unprocessable_entity
      assert_select "p[role='alert']", text: /半角数字10桁/
    end

    assert_empty DeletionRequest.all
  end

  test "staff login requires access password gate before showing login and registration forms" do
    get staff_login_url
    assert_response :success
    assert_select "input[name='gate_password']"
    assert_select "input[name='username']", count: 0

    post staff_login_gate_url, params: { gate_password: "wrongpass" }
    assert_response :unprocessable_entity
    assert_select "p[role='alert']", text: "アクセスパスワードが正しくありません"

    post staff_login_url, params: { username: "test_staff", password: "password123" }
    assert_redirected_to staff_login_url

    post staff_registration_url, params: {
      staff: { username: "new_staff", password: "password123", password_confirmation: "password123" }
    }
    assert_redirected_to staff_login_url
    assert_nil Staff.find_by(username: "new_staff")

    unlock_staff_login_gate
    get staff_login_url
    assert_response :success
    assert_select "input[name='username']"
    assert_select "input[name='staff[username]']"
  end

  test "should register a new staff account after passing gate" do
    unlock_staff_login_gate

    post staff_registration_url, params: {
      staff: {
        username: "new_staff",
        password: "password123",
        password_confirmation: "password123"
      }
    }

    assert_redirected_to lost_item_registration_url
    assert_not_nil Staff.find_by(username: "new_staff")

    get lost_item_registration_url
    assert_response :success
  end

  test "should get lost item registration with 6 place buttons" do
    login_as_staff
    get lost_item_registration_url
    assert_response :success
    PagesHelper::PLACE_AREAS.each do |area|
      assert_select "button[data-place='#{area}']", text: area
    end
    assert_select "input#lost_item_found_place_detail[disabled]"
  end

  test "should get handover registration" do
    login_as_staff
    get handover_registration_url
    assert_response :success
  end

  test "should login with valid credentials" do
    login_as_staff
    assert_redirected_to lost_item_registration_url
  end

  test "should reject invalid credentials" do
    unlock_staff_login_gate
    post staff_login_url, params: { username: "test_staff", password: "wrong" }
    assert_response :unprocessable_entity
  end

  test "should log out and redirect to home" do
    login_as_staff
    delete logout_url
    assert_redirected_to root_url

    get lost_item_registration_url
    assert_redirected_to staff_login_url
  end

  test "should require login for staff pages" do
    get lost_item_registration_url
    assert_redirected_to staff_login_url
  end

  test "should require login to create a lost item" do
    lost_item_count = LostItem.count

    post lost_item_registration_url, params: {
      lost_item: {
        name: "黒い傘",
        found_place: "図書館"
      }
    }

    assert_redirected_to staff_login_url
    assert_equal "ログインが必要です", flash[:alert]
    assert_equal lost_item_count, LostItem.count
  end

  test "should register a lost item with area and detail and show it on home" do
    login_as_staff
    lost_item_count = LostItem.count
    post lost_item_registration_url, params: {
      lost_item: {
        name: "黒い傘",
        found_place_area: "1号館",
        found_place_detail: "101教室",
        found_at: "2026-11-20T10:30",
        feature: "取っ手に赤いテープ",
        category: "傘",
        photo: sample_photo_upload
      }
    }

    assert_redirected_to root_url
    assert_equal lost_item_count + 1, LostItem.count
    created = LostItem.order(:id).last
    assert_equal "1号館 101教室", created.found_place
    assert_nil created.handed_over_at

    get root_url
    assert_response :success
    assert_select "h5", text: "黒い傘"
  end

  test "should require photo when registering a lost item" do
    login_as_staff
    lost_item_count = LostItem.count

    post lost_item_registration_url, params: {
      lost_item: {
        name: "写真なしの傘",
        found_place_area: "1号館"
      }
    }

    assert_response :unprocessable_entity
    assert_select "p[role='alert']", text: /写真を添付してください/
    assert_equal lost_item_count, LostItem.count
  end

  test "should register a missing report without staff login and show it in the list" do
    missing_report_count = MissingReport.count

    post missing_report_registration_url, params: {
      missing_report: {
        name: "青いペンケース",
        lost_place: "体育館",
        lost_at: "2026-11-20T09:15",
        category: "文房具",
        feature: "前面に白い星マーク"
      }
    }

    assert_redirected_to missing_reports_url
    assert_equal missing_report_count + 1, MissingReport.count

    report = MissingReport.order(:code).last
    assert_equal 1, report.code if missing_report_count.zero?
    assert_equal "文房具", report.category

    get missing_reports_url
    assert_response :success
    assert_select "h3", text: "青いペンケース"
  end

  test "should change a lost item status to handed over with recipient info and revert to pending" do
    login_as_staff
    lost_item = create_lost_item!(
      name: "赤い帽子",
      found_place: "屋外 校門",
      found_at: "2026-11-20T08:00",
      feature: "黄色いマーク",
      status: "受け取り前"
    )

    patch lost_item_status_url(lost_item)
    assert_redirected_to handover_registration_url
    assert_equal "受け取り前", lost_item.reload.status
    assert_nil lost_item.handed_over_at

    patch lost_item_status_url(lost_item), params: {
      recipient_student_number: "2026123456",
      recipient_name: "佐藤 花子"
    }

    assert_redirected_to handover_registration_url
    lost_item.reload
    assert_equal "受け取り済み", lost_item.status
    assert_not_nil lost_item.handed_over_at
    assert_equal "2026123456", lost_item.recipient_student_number
    assert_equal "佐藤 花子", lost_item.recipient_name
    assert_equal @staff, lost_item.handed_over_by_staff

    get handover_registration_url
    assert_response :success
    assert_select "p", text: /受け渡し日時:/
    assert_select "p", text: "受取人学籍番号: 2026123456"
    assert_select "p", text: "受取人氏名: 佐藤 花子"
    assert_select "p", text: "対応職員: test_staff"

    get root_url
    assert_response :success
    assert_select "strong", text: "受け渡し日時:"
    assert_no_match(/2026123456/, response.body)
    assert_no_match(/佐藤 花子/, response.body)

    patch lost_item_status_url(lost_item), params: { status: "受け取り前" }
    assert_redirected_to handover_registration_url
    lost_item.reload
    assert_equal "受け取り前", lost_item.status
    assert_nil lost_item.handed_over_at
    assert_nil lost_item.recipient_student_number
    assert_nil lost_item.recipient_name
    assert_nil lost_item.handed_over_by_staff_id
  end

  test "should delete a matching missing report by id" do
    login_as_staff
    report = MissingReport.create!(
      name: "鍵",
      lost_place: "教室",
      lost_at: "2026-11-20T12:00",
      feature: "青いキーホルダー"
    )

    delete missing_report_url(report.code)

    assert_redirected_to handover_registration_url
    assert_not MissingReport.exists?(report.id)
  end

  test "should not delete a missing report when id does not match" do
    login_as_staff

    delete missing_report_url(999999)

    assert_redirected_to handover_registration_url
    follow_redirect!
    assert_select "p[role=alert]", text: "一致する捜索願IDがありません"
  end

  test "should submit a deletion request and show it on handover page" do
    report = MissingReport.create!(
      name: "鍵",
      lost_place: "校舎",
      lost_at: "2026-11-20T13:00"
    )

    post deletion_requests_url, params: {
      deletion_request: {
        missing_report_code: report.code,
        student_number: "1234567890",
        name: "山田 太郎"
      }
    }

    assert_redirected_to missing_report_registration_url
    assert_equal 1, DeletionRequest.count

    login_as_staff
    get handover_registration_url

    assert_response :success
    assert_select "p", text: "申請者学籍番号: 1234567890"
    assert_select "p", text: "申請者氏名: 山田 太郎"
  end

  test "home shows 6 place buttons and filters by name, feature, status, area, detail, and escapes LIKE" do
    create_lost_item!(name: "傘A", feature: "赤い持ち手", found_place: "1号館 101教室", status: "受け取り前")
    create_lost_item!(
      name: "傘B",
      feature: "青い持ち手",
      found_place: "1号館 202教室",
      status: "受け取り済み",
      handed_over_at: 1.day.ago,
      recipient_student_number: "1234567890",
      recipient_name: "山田 太郎",
      handed_over_by_staff: @staff
    )
    create_lost_item!(name: "財布C", feature: "黒い革", found_place: "食堂,familymart レジ前", status: "受け取り前")

    get root_url
    assert_response :success
    PagesHelper::PLACE_AREAS.each do |area|
      assert_select "button[data-place='#{area}']", text: area
    end
    assert_select "input#found_place_detail[disabled]"

    get root_url, params: { found_place_area: "1号館" }
    assert_response :success
    assert_select "h5", text: "傘A"
    assert_select "h5", text: "傘B"
    assert_select "h5", text: "財布C", count: 0
    assert_select "input#found_place_detail[disabled]", count: 0

    get root_url, params: { found_place_area: "1号館", found_place_detail: "101" }
    assert_response :success
    assert_select "h5", text: "傘A"
    assert_select "h5", text: "傘B", count: 0

    get root_url, params: { name: "財布", feature: "黒い" }
    assert_response :success
    assert_select "h5", text: "財布C"
    assert_select "h5", text: "傘A", count: 0

    get root_url, params: { status: "受け取り済み" }
    assert_response :success
    assert_select "h5", text: "傘B"
    assert_select "h5", text: "傘A", count: 0

    get root_url, params: { name: "%" }
    assert_response :success
    assert_select "h5", count: 0
  end

  test "missing reports list shows 6 place buttons and filters by area and detail" do
    MissingReport.create!(name: "マフラー", lost_place: "屋外 駐輪場")
    MissingReport.create!(name: "手袋", lost_place: "屋外 正門")
    MissingReport.create!(name: "USBメモリ", lost_place: "3号館 305教室")

    get missing_reports_url
    assert_response :success
    PagesHelper::PLACE_AREAS.each do |area|
      assert_select "button[data-place='#{area}']", text: area
    end
    assert_select "input#lost_place_detail[disabled]"

    get missing_reports_url, params: { lost_place_area: "屋外" }
    assert_response :success
    assert_select "h3", text: "マフラー"
    assert_select "h3", text: "手袋"
    assert_select "h3", text: "USBメモリ", count: 0
    assert_select "input#lost_place_detail[disabled]", count: 0

    get missing_reports_url, params: { lost_place_area: "屋外", lost_place_detail: "駐輪場" }
    assert_response :success
    assert_select "h3", text: "マフラー"
    assert_select "h3", text: "手袋", count: 0
  end

  test "missing report registration shows 6 place buttons and saves area with detail" do
    get missing_report_registration_url
    assert_response :success
    PagesHelper::PLACE_AREAS.each do |area|
      assert_select "button[data-place='#{area}']", text: area
    end
    assert_select "input#missing_report_lost_place_detail[disabled]"

    post missing_report_registration_url, params: {
      missing_report: {
        name: "学生証",
        lost_place_area: "2号館",
        lost_place_detail: "201教室"
      }
    }
    assert_redirected_to missing_reports_url
    assert_equal "2号館 201教室", MissingReport.order(:id).last.lost_place

    post missing_report_registration_url, params: {
      missing_report: {
        name: "水筒",
        lost_place_area: "食堂,familymart",
        lost_place_detail: ""
      }
    }
    assert_redirected_to missing_reports_url
    assert_equal "食堂,familymart", MissingReport.order(:id).last.lost_place
  end

  test "rejects invalid photo content type on lost item" do
    login_as_staff
    invalid_file = Rack::Test::UploadedFile.new(
      StringIO.new("not an image"),
      "text/plain",
      original_filename: "sample.txt"
    )

    post lost_item_registration_url, params: {
      lost_item: {
        name: "ノート",
        found_place_area: "1号館",
        photo: invalid_file
      }
    }

    assert_response :unprocessable_entity
    assert_select "p[role='alert']", text: /JPEG、PNG、GIF、WebP形式/
  end

  test "automatically deletes handed over lost items after 30 days" do
    expired_item = create_lost_item!(
      name: "30日経過した傘",
      found_place: "1号館",
      status: "受け取り済み",
      handed_over_at: 30.days.ago - 1.minute,
      recipient_student_number: "1234567890",
      recipient_name: "山田 太郎",
      handed_over_by_staff: @staff
    )
    recent_handed_over = create_lost_item!(
      name: "29日経過した傘",
      found_place: "1号館",
      status: "受け取り済み",
      handed_over_at: 29.days.ago,
      recipient_student_number: "1234567890",
      recipient_name: "山田 太郎",
      handed_over_by_staff: @staff
    )
    pending_item = create_lost_item!(
      name: "未受け取りの傘",
      found_place: "1号館",
      status: "受け取り前"
    )

    get root_url
    assert_response :success

    assert_not LostItem.exists?(expired_item.id)
    assert LostItem.exists?(recent_handed_over.id)
    assert LostItem.exists?(pending_item.id)
    assert_select "h5", text: "30日経過した傘", count: 0
    assert_select "h5", text: "29日経過した傘"
    assert_select "h5", text: "未受け取りの傘"
  end

  test "automatically deletes missing reports after 120 days" do
    expired_report = MissingReport.create!(name: "120日前の鍵", lost_place: "1号館")
    expired_report.update_column(:created_at, 120.days.ago - 1.minute)

    recent_report = MissingReport.create!(name: "119日前の鍵", lost_place: "1号館")
    recent_report.update_column(:created_at, 119.days.ago)

    get missing_reports_url
    assert_response :success

    assert_not MissingReport.exists?(expired_report.id)
    assert MissingReport.exists?(recent_report.id)
    assert_select "h3", text: "120日前の鍵", count: 0
    assert_select "h3", text: "119日前の鍵"
  end

  test "notifies matching missing reports on lost item registration and shows them on handover page" do
    report = MissingReport.create!(
      name: "黒い折りたたみ傘",
      lost_place: "2号館 203教室",
      category: "傘",
      feature: "赤いストラップ"
    )

    login_as_staff
    post lost_item_registration_url, params: {
      lost_item: {
        name: "黒い折りたたみ傘",
        found_place_area: "2号館",
        found_place_detail: "203教室",
        category: "傘",
        feature: "赤いストラップ",
        photo: sample_photo_upload
      }
    }

    assert_redirected_to root_url
    assert_match(/一致する可能性のある捜索願が1件あります/, flash[:notice])

    get handover_registration_url
    assert_response :success
    assert_select "p", text: /一致する可能性のある捜索願（1件）/
    assert_select "li", text: /ID: #{report.code}.*黒い折りたたみ傘/
  end
end
