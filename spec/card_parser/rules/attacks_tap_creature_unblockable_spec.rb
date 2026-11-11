# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Whenever ~ attacks, you may tap another untapped creature you control. If you do, ~ can't be blocked this turn.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Scoundrel {1}{U}\nCreature — Merfolk\n" \
      "Whenever ~ attacks, you may tap another untapped creature you control. If you do, ~ can't be blocked this turn.\n2/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:scoundrel) { ResolvePermanent("Parsed Scoundrel", owner: p1) }

  def attack!
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: scoundrel, target: p2)
    current_turn.attackers_declared!
    game.settle!
  end

  it "taps another creature and becomes unblockable when accepted" do
    helper = ResolvePermanent("Parsed Scoundrel", owner: p1)
    attack!
    expect(game.choices.last).to be_a(Magic::Choice::TapUntappedCreature)

    game.resolve_choice!
    game.settle!

    expect(helper).to be_tapped
    expect(scoundrel.unblockable_this_turn?).to be(true)
  end

  it "stays blockable when declined" do
    helper = ResolvePermanent("Parsed Scoundrel", owner: p1)
    attack!
    game.skip_choice!
    game.settle!

    expect(helper).not_to be_tapped
    expect(scoundrel.unblockable_this_turn?).to be(false)
  end

  it "offers no choice without another untapped creature" do
    attack!
    expect(game.choices).to be_empty
    expect(scoundrel.unblockable_this_turn?).to be(false)
  end
end
