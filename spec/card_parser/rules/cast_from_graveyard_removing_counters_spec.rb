# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "You may cast ~ from your graveyard by removing six counters from among creatures you control in addition to paying its other costs." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Greatwurm {4}{G}{G}\nCreature — Wurm\nTrample\n" \
      "You may cast this card from your graveyard by removing six counters from among creatures you control in addition to paying its other costs.\n7/7\n"
  end

  before { load_card(text) }

  let(:wurm) { Card("Parsed Greatwurm", owner: p1) }
  let!(:holder) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def pay_mana(action) = action.pay_mana(generic: { green: 4 }, green: 2)

  before do
    go_to_main_phase!
    holder.add_counter(Magic::Counters::Plus1Plus1, amount: 6)
    p1.add_mana(green: 6)
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  context "from the graveyard" do
    before { p1.graveyard.add(wurm) }

    it "is cast by removing six counters" do
      p1.cast(card: wurm) do |a|
        pay_mana(a)
        a.pay_remove_counters([[holder, Magic::Counters::Plus1Plus1]] * 6)
      end
      game.stack.resolve!

      expect(p1.creatures.map(&:name)).to include("Parsed Greatwurm")
      expect(holder.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(0)
    end

    it "can't be cast without removing the counters" do
      expect { p1.cast(card: wurm) { |a| pay_mana(a) } }.to raise_error(RuntimeError, /Additional costs/)
    end
  end

  it "costs nothing extra from the hand" do
    p1.hand.add(wurm)
    p1.cast(card: wurm) { |a| pay_mana(a) }
    game.stack.resolve!

    expect(p1.creatures.map(&:name)).to include("Parsed Greatwurm")
    expect(holder.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(6)
  end
end
