# frozen_string_literal: true

require "spec_helper"

RSpec.describe "During your turn, you may cast creature spells from among cards you own exiled with ~ by removing three counters from among creatures you control in addition to paying their other costs." do
  include_context "two player game"

  let(:text) do
    "Parsed Counter Warden {B}\nCreature — Elf Warlock\n" \
      "During your turn, you may cast creature spells from among cards you own exiled with ~ by removing three counters from among creatures you control in addition to paying their other costs.\n" \
      "1/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedCounterWarden)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let!(:warden) { ResolvePermanent("Parsed Counter Warden", owner: p1) }
  let!(:holder) { ResolvePermanent("Courser Of Kruphix", owner: p1) }
  let(:bears) { Card("Grizzly Bears", owner: p1) }

  def exile_with_warden(card)
    p1.graveyard.add(card)
    card.exile!
    warden.exiled_cards << card
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets you cast an exiled creature by removing three counters from your creatures" do
    exile_with_warden(bears)
    5.times { holder.add_counter(Magic::Counters::Plus1Plus1) }
    p1.add_mana(green: 2)

    p1.cast(card: bears) do |a|
      a.pay_mana(generic: { green: 1 }, green: 1)
      a.pay_remove_counters([[holder, Magic::Counters::Plus1Plus1]] * 3)
    end
    game.stack.resolve!

    expect(holder.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(2)
    expect(p1.creatures.count { |c| c.name == "Grizzly Bears" }).to eq(1)
  end

  it "cannot be cast without removing the counters" do
    exile_with_warden(bears)
    3.times { holder.add_counter(Magic::Counters::Plus1Plus1) }
    p1.add_mana(green: 2)

    expect { p1.cast(card: bears) { |a| a.pay_mana(generic: { green: 1 }, green: 1) } }.to raise_error(RuntimeError, /Additional costs/)
  end

  it "cannot be cast during an opponent's turn" do
    exile_with_warden(bears)
    3.times { holder.add_counter(Magic::Counters::Plus1Plus1) }
    go_to_main_phase_for!(p2)
    p1.add_mana(green: 2)

    expect { p1.cast(card: bears) { |a| a.pay_mana(generic: { green: 1 }, green: 1) } }.to raise_error(Magic::IllegalAction)
  end

  it "cannot cast a card exiled some other way" do
    bears.exile!
    3.times { holder.add_counter(Magic::Counters::Plus1Plus1) }
    p1.add_mana(green: 2)

    expect { p1.cast(card: bears) { |a| a.pay_mana(generic: { green: 1 }, green: 1) } }.to raise_error(Magic::IllegalAction)
  end

  it "cannot cast a noncreature card exiled with it" do
    shock = Card("Shock", owner: p1)
    exile_with_warden(shock)
    3.times { holder.add_counter(Magic::Counters::Plus1Plus1) }
    p1.add_mana(red: 1)

    expect { p1.cast(card: shock) { |a| a.pay_mana(red: 1) } }.to raise_error(Magic::IllegalAction)
  end
end
