# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Whenever a creature you control attacks alone, it gets +X/+X until end of turn, where X is the number of Kithkin you control.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Imbuer {2}{W}\nCreature — Kithkin\nWhenever a creature you control attacks alone, it gets +X/+X until end of turn, where X is the number of Kithkin you control.\n1/1\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:imbuer) { ResolvePermanent("Parsed Imbuer", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def attack_with(*attackers)
    skip_to_combat!
    current_turn.declare_attackers!
    attackers.each { p1.declare_attacker(attacker: _1, target: p2) }
    current_turn.attackers_declared!
    game.settle!
    game.stack.resolve!
  end

  it "pumps a lone attacker by the number of Kithkin you control" do
    attack_with(bears)

    expect(bears.power).to eq(2 + 1)
    expect(bears.toughness).to eq(2 + 1)
  end

  it "counts every Kithkin you control" do
    ResolvePermanent("Parsed Imbuer", owner: p1)
    attack_with(bears)

    # Two Imbuers, each trigger giving +2/+2.
    expect(bears.power).to eq(2 + 2 + 2)
  end

  it "does nothing when two creatures attack" do
    attack_with(bears, imbuer)

    expect(bears.power).to eq(2)
    expect(imbuer.power).to eq(1)
  end
end
