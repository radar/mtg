# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated suspend, in play" do
  include CardParserHelpers
  include_context "two player game"

  RIFT_BOLT = "Rift Bolt {2}{R}\nSorcery\nRift Bolt deals 3 damage to any target.\nSuspend 1—{R}\n"
  DURKWOOD_BALOTH = "Durkwood Baloth {4}{G}{G}\nCreature — Beast\nSuspend 5—{G}\n5/5\n"
  ANCESTRAL_VISION = "Ancestral Vision\nSorcery\nSuspend 4—{U}\nTarget player draws three cards.\n"

  it "generates suspend with its count and cost" do
    expect(generate(RIFT_BOLT)).to include("suspend 1, { red: 1 }")
    expect(generate("17-Year Cicadas {7}{W}\nSorcery\nSuspend 17 — {0}\nYou gain 1 life.\n")).to include("suspend 17, { generic: 0 }")
  end

  it "marks a card printed without a mana cost" do
    expect(generate(ANCESTRAL_VISION)).to include("no_mana_cost")
    expect(generate(RIFT_BOLT)).not_to include("no_mana_cost")
  end

  context "a sorcery with suspend 1 (Rift Bolt)" do
    before { load_card(RIFT_BOLT) }

    let(:bolt) { Card("Rift Bolt", owner: p1).tap { p1.hand.add(_1) } }

    def suspend!
      p1.add_mana(red: 1)
      p1.suspend(card: bolt) { _1.pay_mana(red: 1) }
    end

    it "is exiled with one time counter, then cast free at its owner's next upkeep" do
      go_to_main_phase!
      suspend!
      expect(bolt.zone).to be_exile
      expect(bolt.time_counters).to eq(1)
      expect(p1.mana_pool.values.sum).to eq(0)

      go_to_main_phase_for!(p2)
      expect(bolt.time_counters).to eq(1) # not on the opponent's upkeep

      p1_life = p1.life
      go_to_main_phase_for!(p1)
      game.settle!
      game.resolve_choice!(target: p2)
      game.stack.resolve!
      game.settle!

      expect(p2.life).to eq(17)
      expect(p1.life).to eq(p1_life)
      expect(bolt.zone).to be_graveyard
    end

    it "can only be suspended when a sorcery could be cast" do
      expect { suspend! }.to raise_error(Magic::IllegalAction)
      expect(bolt.zone).to be_hand

      go_to_main_phase_for!(p2)
      expect { suspend! }.to raise_error(Magic::IllegalAction)
    end
  end

  context "a creature with suspend (Durkwood Baloth)" do
    before { load_card(DURKWOOD_BALOTH) }

    let(:baloth) { Card("Durkwood Baloth", owner: p1).tap { p1.hand.add(_1) } }

    it "counts down each upkeep and enters with haste when cast as the last counter comes off" do
      go_to_main_phase!
      p1.add_mana(green: 1)
      p1.suspend(card: baloth) { _1.pay_mana(green: 1) }
      expect(baloth.time_counters).to eq(5)

      4.times do |i|
        go_to_main_phase_for!(p2)
        go_to_main_phase_for!(p1)
        game.settle!
        expect(baloth.time_counters).to eq(4 - i)
      end

      go_to_main_phase_for!(p2)
      go_to_main_phase_for!(p1)
      game.settle!
      game.stack.resolve!
      game.settle!

      permanent = p1.creatures.find { _1.name == "Durkwood Baloth" }
      expect(permanent).not_to be_nil
      expect(permanent.haste?).to eq(true)
      expect(permanent.can_attack?).to eq(true)
    end
  end

  context "a spell that exiles itself with time counters (Inspiring Refrain)" do
    before do
      load_card("Inspiring Refrain {4}{U}{U}\nSorcery\nDraw two cards. Exile Inspiring Refrain with three time counters on it.\n" \
                "Suspend 3—{2}{U}\n")
      go_to_main_phase!
    end

    let!(:refrain) { Card("Inspiring Refrain", owner: p1).tap { p1.hand.add(_1) } }

    it "draws two, then goes to exile suspended with three time counters" do
      hand_size = p1.hand.cards.size
      p1.add_mana(blue: 6)
      p1.cast(card: refrain) { _1.pay_mana(generic: { blue: 4 }, blue: 2) }
      game.stack.resolve!
      game.settle!

      expect(p1.hand.cards.size).to eq(hand_size + 1) # two drawn, the Refrain itself left the hand
      expect(refrain.zone).to be_exile
      expect(refrain.time_counters).to eq(3)
      expect(refrain.suspended?).to eq(true)
    end
  end

  context "a card with no mana cost (Ancestral Vision)" do
    before do
      load_card(ANCESTRAL_VISION)
      go_to_main_phase!
    end

    let(:vision) { Card("Ancestral Vision", owner: p1).tap { p1.hand.add(_1) } }

    it "can't be cast from hand" do
      expect { p1.cast(card: vision) { _1.targeting(p1) } }.to raise_error(Magic::IllegalAction)
      expect(vision.zone).to be_hand
    end

    it "can be suspended and is cast free when the last counter comes off" do
      p1.add_mana(blue: 1)
      p1.suspend(card: vision) { _1.pay_mana(blue: 1) }
      expect(vision.time_counters).to eq(4)

      4.times do
        go_to_main_phase_for!(p2)
        go_to_main_phase_for!(p1)
        game.settle!
      end
      3.times { p1.library.add(Card("Island", owner: p1)) } # the countdown drew most of the 7-card library
      hand_size = p1.hand.cards.size
      game.resolve_choice!(target: p1)
      game.stack.resolve!
      game.settle!

      expect(p1.hand.cards.size).to eq(hand_size + 3)
      expect(vision.zone).to be_graveyard
    end
  end
end
