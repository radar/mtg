# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever ~ attacks, you may sacrifice another creature. If you do, draw a card and ~ can't be blocked this turn." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Gourmand {1}{B}\nCreature — Vampire\n" \
      "Whenever this creature attacks, you may sacrifice another creature. If you do, draw a card and this creature can't be blocked this turn.\n2/2\n"
  end

  before { load_card(text) }

  let!(:gourmand) { ResolvePermanent("Parsed Gourmand", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:blocker) { ResolvePermanent("Grizzly Bears", owner: p2) }

  before do
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: gourmand, target: p2)
    current_turn.attackers_declared!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "sacrifices, draws and can't be blocked" do
    expect { game.resolve_choice!(sacrifice: bears) }.to change { p1.hand.count }.by(1)
    expect(bears.card.zone).to be_graveyard
    expect { current_turn.declare_blocker(blocker, attacker: gourmand) }.to raise_error(Magic::Game::CombatPhase::IllegalBlock)
  end

  it "does nothing when declined" do
    expect { game.skip_choice! }.not_to(change { p1.hand.count })
    expect(bears.zone).to be_battlefield
    expect { current_turn.declare_blocker(blocker, attacker: gourmand) }.not_to raise_error
  end
end
