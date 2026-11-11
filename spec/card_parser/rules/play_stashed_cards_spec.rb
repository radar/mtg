# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Tinybones, Bauble Burglar's stash lines" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Tinybones {1}{B}\nLegendary Creature — Skeleton Rogue\n" \
      "Whenever an opponent discards a card, exile it from their graveyard with a stash counter on it.\n" \
      "During your turn, you may play cards you don't own with stash counters on them from exile, and mana of any type can be spent to cast those spells.\n" \
      "{3}{B}, {T}: Each opponent discards a card. Activate only as a sorcery.\n1/3\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let!(:tinybones) { ResolvePermanent("Parsed Tinybones", owner: p1) }
  let(:bears) { Card("Grizzly Bears", owner: p2) }

  def discard!(card, player)
    player.hand.add(card)
    card.discard!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles an opponent's discarded card with a stash counter" do
    discard!(bears, p2)
    expect(bears.zone).to be_exile
    expect(bears.stash_counter).to be(true)
  end

  it "ignores your own discards" do
    card = Card("Grizzly Bears", owner: p1)
    discard!(card, p1)
    expect(card.zone).to be_graveyard
  end

  it "lets you cast the stashed card during your turn with mana of any type" do
    discard!(bears, p2)
    p1.add_mana(black: 2)
    p1.cast(card: bears) { _1.pay_mana(generic: { black: 1 }, black: 1) }
    game.stack.resolve!
    permanent = p1.creatures.find { _1.card == bears }
    expect(permanent).not_to be_nil
    expect(permanent.controller).to eq(p1)
  end

  it "doesn't let you cast it during an opponent's turn" do
    discard!(bears, p2)
    ability = tinybones.card.static_abilities.first.new(source: tinybones)
    expect(ability.permits_casting_from_exile?(bears, p1)).to be(true)
    game.next_turn
    expect(ability.permits_casting_from_exile?(bears, p1)).to be(false)
  end
end
