# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::OptionalUntap do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedDozer)
      text = "Parsed Dozer {1}{G}\nCreature — Beast\nYou may choose not to untap ~ during your untap step.\n3/3\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:dozer) { ResolvePermanent("Parsed Dozer", owner: p1) }

  before { dozer.tap! }

  it "untaps by default" do
    dozer.untap_during_untap_step

    expect(dozer).not_to be_tapped
  end

  it "stays tapped when its controller chooses not to untap it" do
    dozer.choose_not_to_untap = true
    dozer.untap_during_untap_step

    expect(dozer).to be_tapped
  end
end
