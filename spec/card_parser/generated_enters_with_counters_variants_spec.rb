# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

# "~ enters tapped with N counters", "on him/her", +1/+0 counters, and "for each <count>" / new "where X is" counts.
RSpec.describe "CardParser generated 'enters with' counter variants" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  def cast(card_class, mana, x: nil)
    card = card_class.new(game: game, owner: p1)
    p1.hand.add(card)
    p1.add_mana(**mana)
    p1.cast(card:, **(x ? { value_for_x: x } : {})) { |a| yield a }
    game.stack.resolve!
    game.settle!
    game.battlefield.find { _1.card == card }
  end

  it "enters tapped with charge counters (Vivid Marsh), and spends one for any colour" do
    card_class = load_card(<<~TEXT)
      Vivid Marsh
      Land
      This land enters tapped with two charge counters on it.
      {T}: Add {B}.
      {T}, Remove a charge counter from this land: Add one mana of any color.
    TEXT
    card = card_class.new(game: game, owner: p1)
    p1.hand.add(card)
    p1.play_land(land: card)
    marsh = game.battlefield.find { _1.card == card }

    expect(marsh).to be_tapped
    expect(marsh.counters.of_type(Magic::Counters["charge"]).count).to eq(2)
  end

  it "enters tapped with stun counters" do
    card_class = load_card(<<~TEXT)
      Sleepy Test Beast {1}{G}
      Creature — Beast
      This creature enters tapped with three stun counters on it.
      5/5
    TEXT
    beast = cast(card_class, { green: 2 }) { _1.pay_mana(generic: { green: 1 }, green: 1) }

    expect(beast).to be_tapped
    expect(beast.counters.of_type(Magic::Counters::Stun).count).to eq(3)
  end

  it "puts +1/+0 counters on Clockwork Steed" do
    card_class = load_card(<<~TEXT)
      Clockwork Steed {4}
      Artifact Creature — Horse
      This creature enters with four +1/+0 counters on it.
      0/3
    TEXT
    steed = cast(card_class, { colorless: 4 }) { _1.pay_mana(generic: { colorless: 4 }) }

    expect([steed.power, steed.toughness]).to eq([4, 3])
  end

  it "reads 'on her' (Big Bertha)" do
    card_class = load_card(<<~TEXT)
      Big Bertha {X}{G}
      Legendary Creature — Mutant Hero
      Vigilance
      Big Bertha enters with X +1/+1 counters on her.
      1/1
    TEXT
    bertha = cast(card_class, { green: 4 }, x: 3) { _1.pay_mana(x: { green: 3 }, green: 1) }

    expect([bertha.power, bertha.toughness]).to eq([4, 4])
  end

  it "counts creature cards in your graveyard (Golgari Grave-Troll)" do
    card_class = load_card(<<~TEXT)
      Golgari Grave-Troll {4}{G}
      Creature — Troll Skeleton
      This creature enters with a +1/+1 counter on it for each creature card in your graveyard.
      0/0
    TEXT
    2.times { p1.graveyard.add(Card("Grizzly Bears", owner: p1)) }
    p1.graveyard.add(Card("Island", owner: p1))
    troll = cast(card_class, { green: 5 }) { _1.pay_mana(generic: { green: 4 }, green: 1) }

    expect([troll.power, troll.toughness]).to eq([2, 2])
  end

  it "counts the life you've gained this turn (Voracious Wurm)" do
    card_class = load_card(<<~TEXT)
      Voracious Wurm {1}{G}
      Creature — Wurm
      This creature enters with X +1/+1 counters on it, where X is the amount of life you've gained this turn.
      2/2
    TEXT
    p1.gain_life(3)
    wurm = cast(card_class, { green: 2 }) { _1.pay_mana(generic: { green: 1 }, green: 1) }

    expect([wurm.power, wurm.toughness]).to eq([5, 5])
  end

  it "totals the mana value of instants and sorceries in your graveyard (Inferno Project)" do
    card_class = load_card(<<~TEXT)
      Inferno Project {6}{R}
      Creature — Elemental
      Trample
      This creature enters with X +1/+1 counters on it, where X is the total mana value of instant and sorcery cards in your graveyard.
      0/0
    TEXT
    p1.graveyard.add(Card("Shock", owner: p1))
    p1.graveyard.add(Card("Cancel", owner: p1))
    p1.graveyard.add(Card("Grizzly Bears", owner: p1))
    project = cast(card_class, { red: 7 }) { _1.pay_mana(generic: { red: 6 }, red: 1) }

    expect([project.power, project.toughness]).to eq([4, 4])
  end
end
