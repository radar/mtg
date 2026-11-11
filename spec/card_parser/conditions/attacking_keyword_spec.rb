# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"~ has flying as long as it's attacking.\" (Kitesail Corsair)" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Kitesail {1}{U}\nCreature — Human Pirate\n~ has flying as long as it's attacking.\n2/1\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:corsair) { ResolvePermanent("Parsed Kitesail", owner: p1) }

  it "doesn't fly when it isn't attacking" do
    game.tick!
    expect(corsair).not_to have_keyword(Magic::Keywords::FLYING)
  end

  it "flies while attacking" do
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: corsair, target: p2)
    current_turn.attackers_declared!
    game.tick!

    expect(corsair).to have_keyword(Magic::Keywords::FLYING)
  end
end
