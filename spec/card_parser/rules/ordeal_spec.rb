# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Ordeal of Nylea's attack and sacrifice triggers" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Ordeal Of Nylea {1}{G}\nEnchantment — Aura\nEnchant creature\n" \
      "Whenever enchanted creature attacks, put a +1/+1 counter on it. Then if it has three or more +1/+1 counters on it, sacrifice this Aura.\n" \
      "When you sacrifice this Aura, search your library for up to two basic land cards, put them onto the battlefield tapped, then shuffle.\n"
  end

  before { load_card(text) }

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:ordeal) do
    ResolvePermanent("Parsed Ordeal Of Nylea", owner: p1).tap do |aura|
      aura.attach_to!(bears)
      game.settle!
    end
  end

  def counters = bears.counters.of_type(Magic::Counters::Plus1Plus1).count

  def attack!
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: bears, target: p2)
    current_turn.attackers_declared!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts a +1/+1 counter on the enchanted creature when it attacks, keeping the Aura below three" do
    attack!
    expect(counters).to eq(1)
    expect(ordeal.zone).not_to be_nil
  end

  it "sacrifices itself at three counters and searches for two basic lands" do
    forests = 2.times.map { Card("Forest", owner: p1) }
    forests.each { p1.library.add(_1) }
    bears.add_counter(Magic::Counters::Plus1Plus1, amount: 2)
    attack!

    expect(counters).to eq(3)
    expect(ordeal.card.zone).to be_graveyard
    search = game.choices.last
    expect(search).to be_a(Magic::Choice::SearchLibrary)
    game.resolve_choice!(targets: forests)
    lands = p1.lands.select { forests.include?(_1.card) }
    expect(lands.size).to eq(2)
    expect(lands).to all(be_tapped)
  end
end
