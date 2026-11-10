# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::MaximumBlockers do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Cavalry {3}{G}\nCreature — Elf Warrior\n~ can't be blocked by more than one creature.\n4/4\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:cavalry) { ResolvePermanent("Parsed Cavalry", owner: p1) }

  def attack!
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(cavalry, target: p2)
    current_turn.attackers_declared!
  end

  it "can be blocked by one creature" do
    blocker = ResolvePermanent("Grizzly Bears", owner: p2)
    attack!

    expect { current_turn.declare_blocker(blocker, attacker: cavalry) }.not_to raise_error
  end

  it "can't be blocked by a second creature" do
    blockers = 2.times.map { ResolvePermanent("Grizzly Bears", owner: p2) }
    attack!
    current_turn.declare_blocker(blockers.first, attacker: cavalry)

    expect { current_turn.declare_blocker(blockers.last, attacker: cavalry) }
      .to raise_error(Magic::Game::CombatPhase::IllegalBlock, /more than 1 creature/)
  end
end
