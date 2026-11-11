# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::ExtraLifeGain do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Vitality Angel {2}{W}\nCreature — Angel\nFlying\nIf you would gain life, you gain that much life plus 1 instead.\n" \
      "~ gets +2/+2 as long as you have 25 or more life.\n2/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "adds 1 to its controller's life gain, not the opponent's, until it leaves" do
    angel = ResolvePermanent("Parsed Vitality Angel", owner: p1)

    angel.trigger_effect(:gain_life, target: p1, life: 3)
    angel.trigger_effect(:gain_life, target: p2, life: 3)

    expect(p1.life).to eq(24)
    expect(p2.life).to eq(23)

    angel.trigger_effect(:gain_life, target: p1, life: 0)
    expect(p1.life).to eq(24)

    angel.destroy!
    game.settle!
    ResolvePermanent("Wood Elves", owner: p1).trigger_effect(:gain_life, target: p1, life: 3)

    expect(p1.life).to eq(27)
  end
end
