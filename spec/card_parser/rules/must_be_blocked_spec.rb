# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::MustBeBlocked do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Brawler {2}{G}\nCreature — Elf\n~ must be blocked if able.\n2/2\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:brawler) { ResolvePermanent("Parsed Brawler", owner: p1) }

  def attack!
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(brawler, target: p2)
    game.settle!
    current_turn.attackers_declared!
  end

  it "makes an unblocked attack illegal when a creature could block" do
    ResolvePermanent("Grizzly Bears", owner: p2)
    attack!

    expect { current_turn.combat_damage! }.to raise_error(Magic::Game::CombatPhase::IllegalBlock, /must be blocked/)
  end

  it "is fine when blocked" do
    blocker = ResolvePermanent("Grizzly Bears", owner: p2)
    attack!
    current_turn.declare_blocker(blocker, attacker: brawler)

    expect { current_turn.combat_damage! }.not_to raise_error
  end
end
