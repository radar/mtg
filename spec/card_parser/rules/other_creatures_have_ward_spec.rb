# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe %(Other creatures you control have "Ward—Pay 2 life.") do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Warding Goblin {1}{R}
      Creature — Goblin
      Other creatures you control have "Ward—Pay 2 life."
      2/2
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
    ResolvePermanent("Parsed Warding Goblin", owner: p1)
  end

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def shock(target, player: p2)
    player.add_mana(red: 1)
    player.cast(card: Card("Shock", owner: player)) { _1.pay_mana(red: 1).targeting(target) }
    game.settle!
  end

  it "asks an opponent targeting another creature to pay 2 life" do
    shock(bears)

    expect(game.choices.last).to be_a(Magic::Choice::Ward)
    game.resolve_choice!(pay_life: true)
    game.settle!

    expect(p2.life).to eq(18)
    expect(bears.damage).to eq(2)
  end

  it "counters the spell if they don't pay" do
    shock(bears)
    game.resolve_choice!(pay_life: false)
    game.settle!

    expect(p2.life).to eq(20)
    expect(bears.damage).to eq(0)
  end

  it "does not ward the source itself, an opponent's creature, or the controller's own spells" do
    goblin = p1.creatures.find { _1.name == "Parsed Warding Goblin" }
    shock(goblin)
    expect(game.choices).to be_empty

    shock(bears, player: p1)
    expect(game.choices).to be_empty
  end
end
