require_relative "test_helper"

# The questions in questions.yml, put to the search as people ask them, both
# ways.
class QuestionsTest < ActiveSupport::TestCase
  QUESTIONS = YAML.load_file(File.join(__dir__, "questions.yml"))

  setup { @connection = connect(user("dana")) }

  QUESTIONS.each do |question|
    test question["ask"] do
      { "ask" => 3, "also" => 6 }.each do |wording, first|
        found = RadiantAssistant::Help.search(question[wording]).map(&:heading)
        place = found.index { _1.end_with?(question["section"]) }
        assert place && place < first, "#{question[wording]}: #{question["section"]} came #{place ? "number #{place + 1}" : "nowhere"} in #{found}"
      end

      answer = ask(@connection, :search_help, words: question["ask"]).to_s
      question["has"].each { |words| assert_includes answer, words.inspect[1..-2] }
    end
  end

  test "each question has an answer to mark against" do
    assert_operator QUESTIONS.size, :>=, 40
    QUESTIONS.each { |question| assert_equal %w[also answer ask has section wrong], question.keys.sort, question["ask"] }
    assert_equal QUESTIONS.size, QUESTIONS.map { _1["ask"] }.uniq.size
  end
end
