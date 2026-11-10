# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::SkipUntapStep do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedSluggard)
      text = "Parsed Sluggard {1}{G}\nCreature — Beast\n~ doesn't untap during your untap step.\n3/3\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:sluggard) { ResolvePermanent("Parsed Sluggard", owner: p1) }

  it "stays tapped through its controller's untap step" do
    sluggard.tap!
    sluggard.untap_during_untap_step

    expect(sluggard).to be_tapped
  end
end
